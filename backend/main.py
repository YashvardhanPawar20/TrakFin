import logging
import os
from datetime import datetime, timezone
from functools import lru_cache
from pathlib import Path
from typing import Annotated, Optional
from uuid import UUID, uuid4

import certifi
import firebase_admin
from dotenv import load_dotenv
from fastapi import Depends, FastAPI, File, Form, Header, HTTPException, UploadFile
from fastapi.responses import JSONResponse
from firebase_admin import auth, credentials
from pymongo import ASCENDING, DESCENDING, MongoClient
from pymongo.errors import DuplicateKeyError, PyMongoError

from schemas.expense import ExpenseWrite
from services.llm_service import TranscriptionError, process_audio

BASE_DIR = Path(__file__).parent
load_dotenv(BASE_DIR / ".env")

log = logging.getLogger("trakfin")

MAX_AUDIO_BYTES = 5 * 1024 * 1024
# The app records AAC in an MP4 container; clients label it in several ways.
AUDIO_TYPES = {
    "audio/m4a": "audio/m4a",
    "audio/x-m4a": "audio/m4a",
    "audio/mp4": "audio/m4a",
    "video/mp4": "audio/m4a",
    "application/octet-stream": "audio/m4a",
    "audio/aac": "audio/aac",
    "audio/wav": "audio/wav",
    "audio/x-wav": "audio/wav",
}


@lru_cache
def get_collection():
    uri, name = os.getenv("MONGODB_URI"), os.getenv("DB_NAME")
    if not uri or not name:
        raise RuntimeError("MONGODB_URI and DB_NAME must be set")
    options = {"serverSelectionTimeoutMS": 8000, "tz_aware": True}
    if uri.startswith("mongodb+srv://"):
        options["tlsCAFile"] = certifi.where()
    collection = MongoClient(uri, **options)[name].expenses
    prepare_indexes(collection)
    return collection


def prepare_indexes(collection):
    # Partial, so documents written before client ids existed stay valid.
    collection.create_index(
        [("user_id", ASCENDING), ("client_id", ASCENDING)],
        unique=True,
        partialFilterExpression={"client_id": {"$type": "string"}},
    )
    collection.create_index([("user_id", ASCENDING), ("created_at", DESCENDING)])


@lru_cache
def get_firebase():
    path = Path(os.getenv("FIREBASE_CREDENTIALS") or "firebase_key.json")
    if not path.is_absolute():
        path = BASE_DIR / path
    return firebase_admin.initialize_app(credentials.Certificate(str(path)))


def current_user(authorization: Annotated[Optional[str], Header()] = None) -> str:
    scheme, _, token = (authorization or "").partition(" ")
    if scheme.lower() != "bearer" or not token:
        raise HTTPException(401, "Sign in required")
    firebase = get_firebase()
    try:
        return auth.verify_id_token(token, app=firebase)["uid"]
    except auth.CertificateFetchError:
        raise HTTPException(503, "Sign-in service unavailable")
    except (auth.InvalidIdTokenError, auth.UserDisabledError, ValueError):
        raise HTTPException(401, "Invalid or expired token")


User = Annotated[str, Depends(current_user)]
Expenses = Annotated[object, Depends(get_collection)]

app = FastAPI(title="TrakFin API")


@app.exception_handler(PyMongoError)
def database_error(_request, exc):
    log.error("Database error: %s", type(exc).__name__)
    return JSONResponse({"detail": "Database unavailable"}, status_code=503)


def now() -> datetime:
    # MongoDB keeps milliseconds; match it so replies equal what is stored.
    value = datetime.now(timezone.utc)
    return value.replace(microsecond=value.microsecond // 1000 * 1000)


def serialize(doc: dict) -> dict:
    out = {k: v for k, v in doc.items() if k not in ("_id", "user_id")}
    out["id"] = doc.get("client_id") or str(doc["_id"])
    for key in ("created_at", "updated_at"):
        value = out.get(key)
        if isinstance(value, datetime):
            if value.tzinfo is None:
                value = value.replace(tzinfo=timezone.utc)
            out[key] = value.isoformat()
    return out


@app.get("/health")
def health(expenses: Expenses):
    expenses.database.client.admin.command("ping")
    return {"status": "ok", "db": "connected"}


@app.post("/capture/voice")
def capture_voice(
    user_id: User,
    expenses: Expenses,
    file: Annotated[UploadFile, File()],
    client_id: Annotated[Optional[UUID], Form()] = None,
    created_at: Annotated[Optional[datetime], Form()] = None,
):
    """Extract a transaction from a recording and store it.

    Retrying with the same client_id returns the stored result, so a lost
    response never creates a second expense.
    """
    key = {"user_id": user_id, "client_id": str(client_id or uuid4())}
    if existing := expenses.find_one(key):
        return {**serialize(existing), "synced": True}

    mime_type = AUDIO_TYPES.get((file.content_type or "").split(";")[0].lower())
    if mime_type is None:
        raise HTTPException(415, "Unsupported audio format")
    audio = file.file.read(MAX_AUDIO_BYTES + 1)
    if not audio:
        raise HTTPException(422, "Empty recording")
    if len(audio) > MAX_AUDIO_BYTES:
        raise HTTPException(413, "Recording is too long")

    try:
        parsed = process_audio(audio, mime_type)
    except TranscriptionError as exc:
        log.warning("Transcription failed: %s", exc)
        raise HTTPException(502, "Could not process the recording, try again")

    doc = {
        **key,
        **parsed.model_dump(),
        "source": "voice",
        "created_at": created_at or now(),
        "updated_at": now(),
    }
    try:
        expenses.insert_one(doc)
    except DuplicateKeyError:  # a parallel retry finished first
        doc = expenses.find_one(key)
    return {**serialize(doc), "synced": True}


@app.get("/expenses")
def list_expenses(user_id: User, expenses: Expenses):
    docs = expenses.find({"user_id": user_id}).sort("created_at", DESCENDING)
    items = [serialize(doc) for doc in docs]
    return {"expenses": items, "count": len(items)}


@app.put("/expenses/{client_id}")
def save_expense(client_id: UUID, expense: ExpenseWrite, user_id: User, expenses: Expenses):
    """Create or update by the id the app generated."""
    key = {"user_id": user_id, "client_id": str(client_id)}
    # Only what the client sent, so an edit cannot blank out other fields.
    fields = expense.model_dump(exclude_unset=True, exclude={"created_at"})
    on_insert = {"created_at": expense.created_at or now()}
    for name in ("transaction_type", "source"):
        if name not in fields:
            on_insert[name] = getattr(expense, name)
    update = {"$set": {**fields, "updated_at": now()}, "$setOnInsert": on_insert}
    try:
        expenses.update_one(key, update, upsert=True)
    except DuplicateKeyError:  # two first writes raced; the row exists now
        expenses.update_one(key, update)
    return serialize(expenses.find_one(key))


@app.delete("/expenses/{client_id}")
def delete_expense(client_id: UUID, user_id: User, expenses: Expenses):
    result = expenses.delete_one({"user_id": user_id, "client_id": str(client_id)})
    return {"deleted": result.deleted_count > 0}


@app.delete("/account/data")
def delete_all_data(user_id: User, expenses: Expenses):
    """Erase everything stored for the signed-in user."""
    return {"deleted": expenses.delete_many({"user_id": user_id}).deleted_count}
