"""Integration checks for the actual HTTP API and on-disk data."""
import json
from pathlib import Path
import sqlite3
import sys
from tempfile import TemporaryDirectory
from threading import Thread
import unittest
from urllib.error import HTTPError
from urllib.request import Request, urlopen
from uuid import uuid4

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "Backend"))
from server import PantryServer


class APITest(unittest.TestCase):
    def setUp(self):
        self.directory = TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        self.database = Path(self.directory.name) / "pantry.sqlite3"
        self.start()
        self.addCleanup(self.stop)

    def start(self):
        self.server = PantryServer(("127.0.0.1", 0), self.database)
        self.thread = Thread(target=self.server.serve_forever, kwargs={"poll_interval": 0.05})
        self.thread.start()
        self.origin = f"http://127.0.0.1:{self.server.server_port}"

    def stop(self):
        self.server.shutdown()
        self.server.server_close()
        self.thread.join()

    def request(self, method, path, body=None, token=None):
        headers = {}
        if body is not None:
            headers["Content-Type"] = "application/json"
        if token:
            headers["Authorization"] = f"Bearer {token}"
        data = json.dumps(body).encode() if body is not None else None
        request = Request(self.origin + path, data=data, headers=headers, method=method)
        try:
            response = urlopen(request, timeout=8)
        except HTTPError as error:
            response = error
        with response:
            content = response.read()
            return response.status, json.loads(content) if content else None

    def register(self, email="home@example.test"):
        status, result = self.request("POST", "/v1/register", {
            "email": email, "password": "test-passphrase!"
        })
        self.assertEqual(status, 201)
        return result["token"]

    @staticmethod
    def item(**changes):
        return {
            "id": str(uuid4()), "name": "Greek yogurt", "category": "Dairy",
            "location": "Fridge", "quantity": 2, "expiry_date": "2028-02-29",
            "notes": "Opened yesterday.", **changes,
        }

    def test_registration_login_logout_and_expiry(self):
        health = self.request("GET", "/health")
        self.assertEqual(health, (200, {"status": "ok", "service": "larder"}))
        self.assertEqual(self.request("GET", "/v1/items")[0], 401)
        original = self.register(" Home@Example.Test ")
        login = {"email": "home@example.test", "password": "test-passphrase!"}
        self.assertEqual(self.request("POST", "/v1/register", login)[0], 409)
        self.assertEqual(self.request("POST", "/v1/login", {**login, "password": "incorrect!"})[0], 401)
        status, session = self.request("POST", "/v1/login", login)
        self.assertEqual(status, 200)
        self.assertNotEqual(original, session["token"])
        self.assertEqual(self.request("POST", "/v1/logout", token=session["token"]), (204, None))
        self.assertEqual(self.request("GET", "/v1/items", token=session["token"])[0], 401)
        self.assertEqual(self.request("GET", "/v1/items", token=original)[0], 200)
        with sqlite3.connect(self.database) as database:
            password, = database.execute("SELECT password_hash FROM accounts").fetchone()
            stored, = database.execute("SELECT token_hash FROM sessions").fetchone()
            self.assertNotEqual(password, login["password"])
            self.assertNotEqual(stored, original)
            database.execute("UPDATE sessions SET expires_at = 0")
        self.assertEqual(self.request("GET", "/v1/items", token=original)[0], 401)

    def test_item_lifecycle_and_retry(self):
        token = self.register()
        item = self.item()
        path = "/v1/items/" + item["id"]
        status, created = self.request("POST", "/v1/items", item, token)
        self.assertEqual(status, 201)
        self.assertEqual(self.request("POST", "/v1/items", item, token), (200, created))
        self.assertEqual(self.request("GET", "/v1/items", token=token)[1]["items"], [created])
        edit = {**item, "quantity": 0, "location": "Freezer", "expiry_date": "2028-03-01", "revision": 1}
        status, saved = self.request("PUT", path, edit, token)
        self.assertEqual(status, 200)
        self.assertEqual(saved["quantity"], 0)
        self.assertEqual(saved["location"], "Freezer")
        self.assertEqual(saved["created_at"], created["created_at"])
        self.assertEqual(saved["revision"], 2)
        self.assertEqual(self.request("PUT", path, edit, token), (200, saved))
        self.assertEqual(self.request("PUT", path, {**edit, "quantity": 4}, token)[0], 409)
        self.assertEqual(self.request("DELETE", path, token=token), (204, None))
        self.assertEqual(self.request("GET", "/v1/items", token=token), (200, {"items": []}))

    def test_accounts_are_isolated(self):
        first = self.register()
        second = self.register("other@example.test")
        item = self.item()
        self.assertEqual(self.request("POST", "/v1/items", item, first)[0], 201)
        self.assertEqual(self.request("GET", "/v1/items", token=second)[1]["items"], [])
        path = "/v1/items/" + item["id"]
        self.assertEqual(self.request("PUT", path, {**item, "revision": 1}, second)[0], 404)
        self.assertEqual(self.request("DELETE", path, token=second)[0], 404)
        self.assertEqual(len(self.request("GET", "/v1/items", token=first)[1]["items"]), 1)

    def test_validation_preserves_inventory(self):
        token = self.register()
        invalid = [
            self.item(expiry_date="2027-02-29"), self.item(name=" "),
            self.item(location="Counter"), self.item(category="Frozen"),
            self.item(quantity=-1), self.item(quantity=True), self.item(notes="x" * 501),
            self.item(notes="bad\uD800"), self.item(id="invalid"),
        ]
        for payload in invalid:
            with self.subTest(payload=repr(payload)):
                self.assertEqual(self.request("POST", "/v1/items", payload, token)[0], 400)
        self.assertEqual(self.request("GET", "/v1/items", token=token)[1]["items"], [])

    def test_inventory_and_session_survive_a_server_restart(self):
        token = self.register()
        item = self.item()
        _, saved = self.request("POST", "/v1/items", item, token)
        self.stop()
        self.start()
        self.assertEqual(self.request("GET", "/v1/items", token=token)[1]["items"], [saved])


if __name__ == "__main__":
    unittest.main(verbosity=2)
