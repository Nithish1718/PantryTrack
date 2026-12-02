"""Larder's JSON API. Run with Python 3.9 or newer."""
import argparse
from contextlib import contextmanager
from datetime import date, datetime, timezone
import hashlib
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import re
import secrets
import sqlite3
from threading import Lock
import time
from urllib.parse import urlsplit
from uuid import UUID

CATEGORIES = ("Dairy", "Grains", "Produce", "Spices")
LOCATIONS = ("Fridge", "Freezer", "Pantry")
EMAIL = re.compile(r"[^\s@]+@[^\s@]+\.[^\s@]+")
SESSION_SECONDS = 30 * 24 * 60 * 60
FIELDS = "id, name, category, location, quantity, expiry_date, notes, created_at, revision"
SCHEMA = """
PRAGMA journal_mode = WAL;
CREATE TABLE IF NOT EXISTS accounts (
    id INTEGER PRIMARY KEY,
    email TEXT NOT NULL UNIQUE,
    salt TEXT NOT NULL,
    password_hash TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS sessions (
    token_hash TEXT PRIMARY KEY,
    account_id INTEGER NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
    expires_at INTEGER NOT NULL
);
CREATE TABLE IF NOT EXISTS items (
    account_id INTEGER NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
    id TEXT NOT NULL,
    name TEXT NOT NULL,
    category TEXT NOT NULL,
    location TEXT NOT NULL,
    quantity INTEGER NOT NULL CHECK (quantity BETWEEN 0 AND 999),
    expiry_date TEXT NOT NULL,
    notes TEXT NOT NULL,
    created_at TEXT NOT NULL,
    revision INTEGER NOT NULL DEFAULT 1,
    PRIMARY KEY (account_id, id)
);
CREATE INDEX IF NOT EXISTS items_recent ON items(account_id, created_at DESC);
"""


class APIError(Exception):
    def __init__(self, status, message):
        super().__init__(message)
        self.status = status


@contextmanager
def connect(path):
    database = sqlite3.connect(path, timeout=10)
    database.row_factory = sqlite3.Row
    database.execute("PRAGMA foreign_keys = ON")
    try:
        with database:
            yield database
    finally:
        database.close()


def password_hash(password, salt):
    return hashlib.pbkdf2_hmac("sha256", password.encode("utf-8"), bytes.fromhex(salt), 600_000).hex()


def token_hash(token):
    return hashlib.sha256(token.encode("ascii")).hexdigest()


def issue_session(database, account_id, email):
    token = secrets.token_urlsafe(32)
    now = int(time.time())
    database.execute("DELETE FROM sessions WHERE expires_at <= ?", (now,))
    database.execute(
        "INSERT INTO sessions VALUES (?, ?, ?)",
        (token_hash(token), account_id, now + SESSION_SECONDS),
    )
    return {"email": email, "token": token}


def credentials(body):
    email = body.get("email")
    password = body.get("password")
    if not isinstance(email, str) or len(email) > 254 or not EMAIL.fullmatch(email.strip()):
        raise APIError(400, "Enter a valid email address.")
    if not isinstance(password, str) or not 8 <= len(password) <= 128:
        raise APIError(400, "Your password must be 8 to 128 characters.")
    return email.strip().lower(), password


def item_id(value):
    try:
        parsed = UUID(value)
        if parsed.version != 4:
            raise ValueError
        return str(parsed)
    except (ValueError, TypeError, AttributeError):
        raise APIError(400, "Invalid pantry item identifier.") from None


def item_fields(body):
    name, notes = body.get("name"), body.get("notes")
    category, location = body.get("category"), body.get("location")
    quantity, expiry = body.get("quantity"), body.get("expiry_date")
    if not isinstance(name, str) or not 1 <= len(name.strip()) <= 80:
        raise APIError(400, "Enter an item name of 1 to 80 characters.")
    if category not in CATEGORIES or location not in LOCATIONS:
        raise APIError(400, "Select a valid category and storage location.")
    if type(quantity) is not int or not 0 <= quantity <= 999:
        raise APIError(400, "Quantity must be a whole number between 0 and 999.")
    if not isinstance(notes, str) or len(notes.strip()) > 500:
        raise APIError(400, "Storage notes can contain up to 500 characters.")
    if not isinstance(expiry, str) or not re.fullmatch(r"[0-9]{4}-[0-9]{2}-[0-9]{2}", expiry):
        raise APIError(400, "Select a valid expiry date.")
    try:
        date.fromisoformat(expiry)
    except ValueError:
        raise APIError(400, "Select a valid expiry date.") from None
    return (name.strip(), category, location, quantity, expiry, notes.strip())


class RateLimit:
    """Bound authentication work per address without retaining a permanent access log."""

    def __init__(self):
        self.lock = Lock()
        self.window = None
        self.counts = {}

    def check(self, address):
        window = int(time.monotonic() // 60)
        with self.lock:
            if window != self.window:
                self.window = window
                self.counts.clear()
            count = self.counts.get(address, 0)
            if count >= 30 or (count == 0 and len(self.counts) >= 4096):
                raise APIError(429, "Too many sign-in attempts. Try again in a minute.")
            self.counts[address] = count + 1


class PantryServer(ThreadingHTTPServer):
    daemon_threads = True

    def __init__(self, address, database):
        self.database_path = database
        self.rate_limit = RateLimit()
        database.parent.mkdir(parents=True, exist_ok=True)
        with connect(database) as connection:
            connection.executescript(SCHEMA)
        super().__init__(address, Handler)

    def get_request(self):
        connection, address = super().get_request()
        connection.settimeout(15)
        return connection, address


class Handler(BaseHTTPRequestHandler):
    server_version = "Larder"

    def log_request(self, code="-", size="-"):
        # Avoid putting request URLs, tokens, or submitted values in logs.
        self.log_message("%s %s", self.command, code)

    def do_GET(self):
        self.handle_api()

    def do_POST(self):
        self.handle_api()

    def do_PUT(self):
        self.handle_api()

    def do_DELETE(self):
        self.handle_api()

    def handle_api(self):
        try:
            path = urlsplit(self.path).path
            status, result = self.route(path)
        except APIError as error:
            status, result = error.status, {"error": str(error)}
        except (TimeoutError, ConnectionResetError, BrokenPipeError):
            return
        except Exception as error:
            self.log_error("Request failed (%s)", type(error).__name__)
            status, result = 500, {"error": "The server could not complete this request."}
        try:
            encoded = json.dumps(result).encode("utf-8") if result is not None else b""
            self.send_response(status)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(encoded)))
            self.send_header("Cache-Control", "no-store")
            self.send_header("X-Content-Type-Options", "nosniff")
            self.end_headers()
            if encoded:
                self.wfile.write(encoded)
        except (TimeoutError, ConnectionResetError, BrokenPipeError):
            return

    def body(self):
        if self.headers.get_content_type() != "application/json":
            raise APIError(415, "Send JSON data for this request.")
        try:
            length = int(self.headers.get("Content-Length", "0"))
        except ValueError:
            raise APIError(400, "Invalid request length.") from None
        if not 0 < length <= 16_384:
            raise APIError(413, "The request body is empty or too large.")
        try:
            body = json.loads(self.rfile.read(length))
            if not isinstance(body, dict):
                raise ValueError
            # Reject unpaired Unicode surrogates before they reach SQLite.
            json.dumps(body, ensure_ascii=False).encode("utf-8")
        except (ValueError, UnicodeError, RecursionError):
            raise APIError(400, "Invalid JSON data.") from None
        return body

    def authenticate(self, database):
        header = self.headers.get("Authorization", "")
        match = re.fullmatch(r"Bearer ([A-Za-z0-9_-]{43})", header)
        if match is None:
            raise APIError(401, "Sign in to access your pantry.")
        hashed = token_hash(match.group(1))
        row = database.execute(
            "SELECT account_id FROM sessions WHERE token_hash = ? AND expires_at > ?",
            (hashed, int(time.time())),
        ).fetchone()
        if row is None:
            raise APIError(401, "Your session has ended. Sign in again.")
        return row["account_id"], hashed

    def route(self, path):
        method = self.command
        if method == "GET" and path == "/health":
            with connect(self.server.database_path) as database:
                database.execute("SELECT 1 FROM accounts LIMIT 1").fetchone()
            return 200, {"status": "ok", "service": "larder"}
        if method == "POST" and path in ("/v1/register", "/v1/login"):
            self.server.rate_limit.check(self.client_address[0])
            email, password = credentials(self.body())
            with connect(self.server.database_path) as database:
                if path == "/v1/register":
                    return self.register(database, email, password)
                return self.login(database, email, password)
        is_items = path == "/v1/items"
        is_item = path.startswith("/v1/items/") and path.count("/") == 3
        is_logout = path == "/v1/logout" and method == "POST"
        if not (is_items or is_item or is_logout):
            raise APIError(404, "This endpoint does not exist.")
        with connect(self.server.database_path) as database:
            account_id, hashed = self.authenticate(database)
            if is_logout:
                database.execute("DELETE FROM sessions WHERE token_hash = ?", (hashed,))
                return 204, None
            if is_items and method == "GET":
                rows = database.execute(
                    f"SELECT {FIELDS} FROM items WHERE account_id = ? ORDER BY created_at DESC, id",
                    (account_id,),
                )
                return 200, {"items": [dict(row) for row in rows]}
            if is_items and method == "POST":
                return self.add_item(database, account_id)
            if is_item:
                identifier = item_id(path.rsplit("/", 1)[1])
                if method == "PUT":
                    return self.edit_item(database, account_id, identifier)
                if method == "DELETE":
                    result = database.execute(
                        "DELETE FROM items WHERE account_id = ? AND id = ?", (account_id, identifier)
                    )
                    if result.rowcount == 0:
                        raise APIError(404, "This item is no longer in your pantry.")
                    return 204, None
        raise APIError(405, "This method is unavailable for the requested endpoint.")

    @staticmethod
    def register(database, email, password):
        salt = secrets.token_hex(16)
        hashed = password_hash(password, salt)
        result = database.execute(
            "INSERT INTO accounts(email, salt, password_hash) VALUES (?, ?, ?) "
            "ON CONFLICT(email) DO NOTHING",
            (email, salt, hashed),
        )
        if result.rowcount == 0:
            raise APIError(409, "An account already uses that email. Sign in to continue.")
        return 201, issue_session(database, result.lastrowid, email)

    @staticmethod
    def login(database, email, password):
        row = database.execute("SELECT * FROM accounts WHERE email = ?", (email,)).fetchone()
        hashed = password_hash(password, row["salt"] if row else "00" * 16)
        matches = secrets.compare_digest(hashed, row["password_hash"] if row else "0" * 64)
        if row is None or not matches:
            raise APIError(401, "The email or password is incorrect.")
        return 200, issue_session(database, row["id"], email)

    @staticmethod
    def find_item(database, account, identifier):
        row = database.execute(
            f"SELECT {FIELDS} FROM items WHERE account_id = ? AND id = ?", (account, identifier)
        ).fetchone()
        if row is None:
            raise APIError(404, "This item is no longer in your pantry.")
        return dict(row)

    def add_item(self, database, account):
        body = self.body()
        identifier = item_id(body.get("id"))
        values = item_fields(body)
        created = datetime.now(timezone.utc).isoformat(timespec="microseconds").replace("+00:00", "Z")
        result = database.execute(
            """INSERT INTO items(account_id, id, name, category, location, quantity,
                                 expiry_date, notes, created_at)
               VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
               ON CONFLICT(account_id, id) DO NOTHING""",
            (account, identifier, *values, created),
        )
        return (201 if result.rowcount else 200), self.find_item(database, account, identifier)

    def edit_item(self, database, account, identifier):
        body = self.body()
        values = item_fields(body)
        revision = body.get("revision")
        if type(revision) is not int or not 1 <= revision <= 2**53 - 1:
            raise APIError(400, "Refresh the item and try again.")
        result = database.execute(
            """UPDATE items SET name = ?, category = ?, location = ?, quantity = ?,
                                expiry_date = ?, notes = ?, revision = revision + 1
               WHERE account_id = ? AND id = ? AND revision = ?""",
            (*values, account, identifier, revision),
        )
        current = self.find_item(database, account, identifier)
        if result.rowcount == 0:
            if current["revision"] == revision + 1 and tuple(
                current[key] for key in ("name", "category", "location", "quantity", "expiry_date", "notes")
            ) == values:
                return 200, current  # The first update may have succeeded before the connection dropped.
            raise APIError(409, "This item changed on another device. Close the editor and refresh.")
        return 200, current


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--host", default=os.environ.get("LARDER_HOST", "127.0.0.1"))
    parser.add_argument("--port", type=int, default=os.environ.get("PORT", "8765"))
    parser.add_argument(
        "--database", type=Path,
        default=Path(os.environ.get("LARDER_DATABASE", "data/larder.sqlite3")),
    )
    args = parser.parse_args()
    with PantryServer((args.host, args.port), args.database) as server:
        print(f"Larder API listening on {args.host}:{server.server_port}", flush=True)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass


if __name__ == "__main__":
    main()
