from uuid import uuid4

import pytest

import main
from schemas.expense import ParsedTransaction
from services.llm_service import TranscriptionError

ALICE = {"Authorization": "Bearer alice"}
BOB = {"Authorization": "Bearer bob"}
AUDIO = {"file": ("a.m4a", b"sound", "audio/m4a")}


@pytest.fixture
def ai(monkeypatch):
    calls = []

    def fake(audio, mime_type):
        calls.append(mime_type)
        return ParsedTransaction(
            title="Coffee",
            amount=250,
            category="Food",
            payment_source="HDFC",
            transaction_type="expense",
            raw_text="coffee 250",
        )

    monkeypatch.setattr(main, "process_audio", fake)
    return calls


@pytest.mark.parametrize(
    "method,path",
    [
        ("GET", "/expenses"),
        ("POST", "/capture/voice"),
        ("PUT", f"/expenses/{uuid4()}"),
        ("DELETE", f"/expenses/{uuid4()}"),
        ("DELETE", "/account/data"),
        ("GET", "/profile"),
        ("PUT", "/profile"),
    ],
)
@pytest.mark.parametrize("header", [None, "Bearer bad", "Bearer", "Basic alice"])
def test_every_data_route_needs_a_valid_login(client, method, path, header):
    headers = {"Authorization": header} if header else {}
    assert client.request(method, path, headers=headers).status_code == 401


def test_voice_is_saved_for_the_speaker_only(client, ai):
    body = client.post("/capture/voice", headers=ALICE, files=AUDIO).json()
    assert (body["amount"], body["payment_source"], body["synced"]) == (250, "HDFC", True)
    assert client.get("/expenses", headers=ALICE).json()["count"] == 1
    assert client.get("/expenses", headers=BOB).json()["count"] == 0


def test_voice_retry_does_not_duplicate(client, ai):
    data = {"client_id": str(uuid4())}
    first = client.post("/capture/voice", headers=ALICE, files=AUDIO, data=data).json()
    again = client.post("/capture/voice", headers=ALICE, files=AUDIO, data=data).json()
    assert first == again
    assert len(ai) == 1


def test_ai_failure_is_an_error_and_saves_nothing(client, monkeypatch, expenses):
    def fail(*_):
        raise TranscriptionError("boom")

    monkeypatch.setattr(main, "process_audio", fail)
    assert client.post("/capture/voice", headers=ALICE, files=AUDIO).status_code == 502
    assert expenses.count_documents({}) == 0


def test_bad_uploads_are_rejected(client, ai, monkeypatch):
    monkeypatch.setattr(main, "MAX_AUDIO_BYTES", 10)

    def send(data, kind):
        return client.post(
            "/capture/voice", headers=ALICE, files={"file": ("a", data, kind)}
        ).status_code

    assert send(b"x" * 11, "audio/m4a") == 413
    assert send(b"", "audio/m4a") == 422
    assert send(b"x", "text/html") == 415
    assert ai == []


def test_edit_keeps_unsent_fields_and_creation_time(client):
    url = f"/expenses/{uuid4()}"
    created = client.put(
        url,
        headers=ALICE,
        json={"title": "Pay", "amount": 10, "transaction_type": "income", "payment_source": "Cash"},
    ).json()
    edited = client.put(url, headers=ALICE, json={"title": "Pay day", "amount": 20}).json()
    assert (edited["title"], edited["amount"]) == ("Pay day", 20)
    assert (edited["transaction_type"], edited["payment_source"]) == ("income", "Cash")
    assert edited["created_at"] == created["created_at"]


def test_users_cannot_touch_each_others_expenses(client):
    url = f"/expenses/{uuid4()}"
    client.put(url, headers=ALICE, json={"title": "Secret", "amount": 1})
    assert client.delete(url, headers=BOB).json() == {"deleted": False}
    client.put(url, headers=BOB, json={"title": "Mine", "amount": 2})
    client.delete("/account/data", headers=BOB)
    items = client.get("/expenses", headers=ALICE).json()["expenses"]
    assert [e["title"] for e in items] == ["Secret"]
    assert client.delete(url, headers=ALICE).json() == {"deleted": True}


@pytest.mark.parametrize("amount", [-1, "NaN"])
def test_invalid_amounts_are_rejected(client, amount):
    r = client.put(f"/expenses/{uuid4()}", headers=ALICE, json={"title": "x", "amount": amount})
    assert r.status_code == 422


def test_deleted_expense_stays_deleted(client, ai):
    data = {"client_id": str(uuid4())}
    url = f"/expenses/{data['client_id']}"
    client.post("/capture/voice", headers=ALICE, files=AUDIO, data=data)
    client.delete(url, headers=ALICE)
    retry = client.post("/capture/voice", headers=ALICE, files=AUDIO, data=data)
    assert retry.status_code == 410
    assert client.put(url, headers=ALICE, json={"title": "x"}).status_code == 410
    assert client.get("/expenses", headers=ALICE).json()["count"] == 0


@pytest.mark.parametrize("path", ["/account/data", "/expenses/{id}"])
def test_delete_during_transcription_wins(client, monkeypatch, expenses, path):
    client_id = str(uuid4())

    def slow(*_):
        client.delete(path.format(id=client_id), headers=ALICE)
        return ParsedTransaction(title="x", amount=1, category="y", transaction_type="expense")

    monkeypatch.setattr(main, "process_audio", slow)
    r = client.post(
        "/capture/voice", headers=ALICE, files=AUDIO, data={"client_id": client_id}
    )
    assert r.status_code == 410
    assert expenses.count_documents({"title": "x"}) == 0


def test_times_need_an_offset(client, ai):
    naive = "2027-01-01T02:00:00"
    r = client.post("/capture/voice", headers=ALICE, files=AUDIO, data={"created_at": naive})
    assert r.status_code == 422
    url = f"/expenses/{uuid4()}"
    body = {"title": "x", "created_at": naive}
    assert client.put(url, headers=ALICE, json=body).status_code == 422
    body["created_at"] += "+05:30"
    saved = client.put(url, headers=ALICE, json=body).json()
    assert saved["created_at"].startswith("2026-12-31T20:30:00")


@pytest.mark.parametrize("chunked", [False, True])
def test_huge_uploads_stop_before_login(client, chunked):
    data = b"x" * (main.MAX_BODY_BYTES + 1)
    r = client.post(
        "/capture/voice",
        content=iter([data[:100], data[100:]]) if chunked else data,
        headers={"Content-Type": "multipart/form-data; boundary=b"},
    )
    assert r.status_code == 413


def test_profile_is_private_and_erasable(client):
    client.put("/profile", headers=ALICE, json={"profile": {"user_currency": "INR"}})
    assert client.get("/profile", headers=ALICE).json()["profile"] == {"user_currency": "INR"}
    assert client.get("/profile", headers=BOB).json()["profile"] is None
    client.delete("/account/data", headers=ALICE)
    assert client.get("/profile", headers=ALICE).json()["profile"] is None


def test_claiming_legacy_data(client, expenses):
    from scripts.claim_legacy_data import claim

    expenses.insert_many([{"user_id": "demo_user", "title": t} for t in "ab"])
    assert claim(expenses, "alice") == 2
    for item in client.get("/expenses", headers=ALICE).json()["expenses"]:
        r = client.delete(f"/expenses/{item['id']}", headers=ALICE)
        assert r.json() == {"deleted": True}


def test_profile_from_an_outdated_copy_is_refused(client):
    first = client.put("/profile", headers=ALICE, json={"profile": {"a": 1}}).json()["revision"]
    assert client.put("/profile", headers=ALICE, json={"profile": {"a": 2}}).status_code == 409
    ok = client.put("/profile", headers=ALICE, json={"profile": {"a": 3}, "seen": first})
    assert ok.status_code == 200
    assert client.put("/profile", headers=ALICE, json={"profile": {"a": 4}, "seen": first}).status_code == 409
    assert client.get("/profile", headers=ALICE).json()["profile"] == {"a": 3}


def test_older_expenses_get_an_id_that_can_be_edited(client, expenses):
    expenses.insert_one({"user_id": "alice", "title": "Tea", "amount": 20, "created_at": main.now()})
    item = client.get("/expenses", headers=ALICE).json()["expenses"][0]
    assert client.get("/expenses", headers=ALICE).json()["expenses"][0]["id"] == item["id"]
    assert client.delete(f"/expenses/{item['id']}", headers=ALICE).json()["deleted"]


def test_backup_restores_only_what_is_missing(expenses):
    from io import BytesIO

    from scripts.backup import dump, restore

    created = main.now()
    expenses.insert_one({"_id": 1, "amount": 250.0, "title": "चाय", "created_at": created})
    expenses.insert_one({"_id": 2, "amount": 60})
    expenses.database.profiles.insert_one({"_id": "alice", "profile": {}})
    saved = BytesIO()
    assert dump(expenses.database, saved) == 3

    expenses.delete_one({"_id": 1})
    expenses.update_one({"_id": 2}, {"$set": {"amount": 70}})
    saved.seek(0)
    assert restore(expenses.database, saved) == 1
    assert expenses.find_one({"_id": 1}) == {
        "_id": 1, "amount": 250.0, "title": "चाय", "created_at": created
    }
    assert expenses.find_one({"_id": 2})["amount"] == 70


def test_restore_keeps_erased_data_erased(client, expenses):
    from io import BytesIO

    from scripts.backup import dump, restore

    db = expenses.database
    for user in ("alice", "bob"):
        expenses.insert_one({"_id": user, "user_id": user, "amount": 5})
        db.profiles.insert_one({"_id": user, "profile": {}})
    saved = BytesIO()
    assert dump(db, saved) == 4

    assert client.delete("/account/data", headers={"Authorization": "Bearer alice"}).status_code == 200
    expenses.delete_many({})
    db.profiles.delete_many({})
    saved.seek(0)
    assert restore(db, saved) == 2
    assert [d["_id"] for d in expenses.find()] == ["bob"]
    assert [d["_id"] for d in db.profiles.find()] == ["bob"]
