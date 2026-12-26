import sys
from pathlib import Path

import mongomock
import pytest
from fastapi.testclient import TestClient

sys.path.insert(0, str(Path(__file__).parent.parent))
import main  # noqa: E402


@pytest.fixture
def expenses():
    collection = mongomock.MongoClient(tz_aware=True).db.expenses
    main.prepare_indexes(collection)
    return collection


@pytest.fixture
def client(expenses, monkeypatch):
    """Tokens are the user id itself; 'bad' is rejected like an expired one."""

    def verify(token, app=None):
        if token == "bad":
            raise main.auth.InvalidIdTokenError("expired")
        return {"uid": token}

    monkeypatch.setattr(main, "get_firebase", lambda: None)
    monkeypatch.setattr(main.auth, "verify_id_token", verify)
    main.app.dependency_overrides[main.get_collection] = lambda: expenses
    yield TestClient(main.app)
    main.app.dependency_overrides.clear()
