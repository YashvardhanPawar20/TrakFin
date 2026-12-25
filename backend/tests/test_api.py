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
            title="Coffee", amount=250, category="Food", payment_source="HDFC", raw_text="coffee 250"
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
