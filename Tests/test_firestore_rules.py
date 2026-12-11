"""Exercise the production rules in the local Firebase emulators."""
import json
import os
from urllib.error import HTTPError
from urllib.request import Request, urlopen
from uuid import uuid4

os.environ.setdefault("NO_PROXY", "127.0.0.1,localhost")
project = "demo-larder"
database = f"projects/{project}/databases/(default)"
firestore = f"http://127.0.0.1:8788/v1/{database}/documents"
auth = "http://127.0.0.1:8790/identitytoolkit.googleapis.com/v1/accounts:signUp?key=fake-api-key"


def request(method, url, body=None, token=None):
    headers = {"Content-Type": "application/json"}
    if token:
        headers["Authorization"] = f"Bearer {token}"
    payload = json.dumps(body).encode() if body is not None else None
    try:
        with urlopen(Request(url, data=payload, headers=headers, method=method), timeout=10) as response:
            raw = response.read()
            return response.status, json.loads(raw) if raw else {}
    except HTTPError as error:
        return error.code, json.load(error)


def expect_status(result, expected):
    status, body = result
    assert status == expected, (status, expected, body)
    return body


def account():
    data = {"email": f"{uuid4()}@example.test", "password": "pantry-test-password", "returnSecureToken": True}
    result = expect_status(request("POST", auth, data), 200)
    return result["localId"], result["idToken"]


def write_document(path, data, token, *, create=False):
    operation = {"update": {"name": f"{database}/documents/{path}", "fields": data}}
    if create:
        operation["updateTransforms"] = [{"fieldPath": "createdAt", "setToServerValue": "REQUEST_TIME"}]
        operation["currentDocument"] = {"exists": False}
    return request("POST", firestore + ":commit", {"writes": [operation]}, token)


def run():
    owner, owner_token = account()
    _, guest_token = account()
    item = f"users/{owner}/items/{uuid4()}"
    url = f"{firestore}/{item}"
    values = {
        "name": {"stringValue": "Milk"},
        "category": {"stringValue": "Dairy"},
        "location": {"stringValue": "Fridge"},
        "quantity": {"integerValue": "2"},
        "expiryDate": {"stringValue": "2030-01-04"},
        "notes": {"stringValue": "Top shelf"},
        "revision": {"integerValue": "1"},
    }
    expect_status(write_document(item, values, guest_token, create=True), 403)
    invalid = {**values, "quantity": {"integerValue": "-1"}}
    expect_status(write_document(item, invalid, owner_token, create=True), 403)
    expect_status(write_document(item, values, owner_token, create=True), 200)

    existing = expect_status(request("GET", url, token=owner_token), 200)["fields"]
    expect_status(request("GET", url, token=guest_token), 403)
    expect_status(request("GET", url), 403)
    expect_status(request("GET", f"{firestore}/users/{owner}/items", token=guest_token), 403)
    listed = expect_status(request("GET", f"{firestore}/users/{owner}/items", token=owner_token), 200)
    assert len(listed["documents"]) == 1

    changed = {**existing, "quantity": {"integerValue": "1"}, "revision": {"integerValue": "2"}}
    expect_status(write_document(item, changed, guest_token), 403)
    expect_status(write_document(item, changed, owner_token), 200)
    expect_status(write_document(item, changed, owner_token), 403)
    changed_created_at = {**changed, "revision": {"integerValue": "3"},
                          "createdAt": {"timestampValue": "2030-01-01T00:00:00Z"}}
    expect_status(write_document(item, changed_created_at, owner_token), 403)
    expect_status(request("DELETE", url, token=guest_token), 403)
    expect_status(request("DELETE", url, token=owner_token), 200)
    expect_status(request("GET", url, token=owner_token), 404)
    print("Firestore rules passed for valid grocery operations, account isolation, validation, and revisions.")


if __name__ == "__main__":
    run()
