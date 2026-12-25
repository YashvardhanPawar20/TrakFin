import logging
import os
from datetime import datetime, timezone
from functools import lru_cache
from pathlib import Path
from threading import Lock
from typing import Annotated, Optional
from uuid import UUID, uuid4

import certifi
import firebase_admin
from dotenv import load_dotenv
from fastapi import Depends, FastAPI, File, Form, Header, HTTPException, UploadFile
from fastapi.responses import JSONResponse
from firebase_admin import auth, credentials
from pydantic import AwareDatetime
from pymongo import ASCENDING, DESCENDING, MongoClient, ReturnDocument
from pymongo.errors import DuplicateKeyError, PyMongoError

from schemas.expense import ExpenseWrite, Profile
from services.llm_service import TranscriptionError, process_audio

BASE_DIR = Path(__file__).parent
load_dotenv(BASE_DIR / ".env")

log = logging.getLogger("trakfin")

MAX_AUDIO_BYTES = 5 * 1024 * 1024
MAX_BODY_BYTES = MAX_AUDIO_BYTES + 64 * 1024  # room for the form fields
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


# lru_cache alone lets two first requests both run the setup below.
_setup_lock = Lock()


def get_collection():
    with _setup_lock:
        return _connect()


@lru_cache
def _connect():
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


def get_firebase():
    with _setup_lock:
        return _init_firebase()


@lru_cache
def _init_firebase():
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

class BodyTooLarge(Exception):
    pass


class BodyLimit:
    """Stop oversized uploads while they arrive, before login is checked."""

    def __init__(self, app):
        self.app = app

    async def __call__(self, scope, receive, send):
        if scope["type"] != "http":
            return await self.app(scope, receive, send)

        refuse = JSONResponse({"detail": "Request is too large"}, status_code=413)
        length = dict(scope["headers"]).get(b"content-length", b"0")
        if not length.isdigit() or int(length) > MAX_BODY_BYTES:
            return await refuse(scope, receive, send)

        received = 0
        started = False

        async def limited_receive():
            nonlocal received
            message = await receive()
            received += len(message.get("body", b""))
            if received > MAX_BODY_BYTES:
                raise BodyTooLarge
            return message

        async def tracked_send(message):
            nonlocal started
            # FastAPI turns our exception into its own 400; drop that reply.
            if received > MAX_BODY_BYTES and not started:
                return
            started = True
            await send(message)

        try:
            await self.app(scope, limited_receive, tracked_send)
        except BodyTooLarge:
            pass
        if received > MAX_BODY_BYTES and not started:
            await refuse(scope, receive, send)


app = FastAPI(title="TrakFin API")
app.add_middleware(BodyLimit)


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


def live(doc: Optional[dict]) -> dict:
    """A deleted expense keeps only its id, so late retries cannot revive it."""
    if doc is None or doc.get("deleted"):
        raise HTTPException(410, "This expense was deleted")
    return doc


def erasures(expenses):
    return expenses.database.erasures


def profiles(expenses):
    return expenses.database.profiles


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
    created_at: Annotated[Optional[AwareDatetime], Form()] = None,
):
    """Extract a transaction from a recording and store it.

    Retrying with the same client_id returns the stored result, so a lost
    response never creates a second expense.
    """
    started = now()
    key = {"user_id": user_id, "client_id": str(client_id or uuid4())}
    if existing := expenses.find_one(key):
        return {**serialize(live(existing)), "synced": True}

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
    except DuplicateKeyError:  # a parallel retry or a delete got there first
        doc = live(expenses.find_one(key))
    # The account may have been erased while the AI was working.
    if erasures(expenses).find_one({"_id": user_id, "erased_at": {"$gte": started}}):
        expenses.delete_one(key)
        raise HTTPException(410, "This expense was deleted")
    return {**serialize(doc), "synced": True}


@app.get("/expenses")
def list_expenses(user_id: User, expenses: Expenses):
    docs = expenses.find({"user_id": user_id, "deleted": {"$ne": True}}).sort("created_at", DESCENDING)
    items = []
    for doc in docs:
        if not doc.get("client_id"):  # from before the app chose the ids
            # Only if still missing: a parallel request may have chosen one.
            expenses.update_one(
                {"_id": doc["_id"], "client_id": None},
                {"$set": {"client_id": str(uuid4())}},
            )
            doc = expenses.find_one({"_id": doc["_id"], "deleted": {"$ne": True}})
            if doc is None:
                continue
        items.append(serialize(doc))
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

    def write(upsert):
        return expenses.find_one_and_update(
            {**key, "deleted": {"$ne": True}},
            update,
            upsert=upsert,
            return_document=ReturnDocument.AFTER,
        )

    try:
        doc = write(upsert=True)
    except DuplicateKeyError:  # deleted, or a parallel first write won
        doc = write(upsert=False)
    return serialize(live(doc))


@app.delete("/expenses/{client_id}")
def delete_expense(client_id: UUID, user_id: User, expenses: Expenses):
    key = {"user_id": user_id, "client_id": str(client_id)}
    before = expenses.find_one_and_replace(
        key, {**key, "deleted": True, "updated_at": now()}, upsert=True
    )
    return {"deleted": bool(before) and not before.get("deleted")}


@app.get("/profile")
def get_profile(user_id: User, expenses: Expenses):
    doc = profiles(expenses).find_one({"_id": user_id})
    if doc is None:
        return {"profile": None, "revision": None}
    return {"profile": doc["profile"], "revision": doc.get("revision")}


@app.put("/profile")
def save_profile(body: Profile, user_id: User, expenses: Expenses):
    """Replace the profile, unless another phone saved one in the meantime."""
    revision = str(uuid4())
    try:
        profiles(expenses).replace_one(
            {"_id": user_id, "revision": body.seen},
            {"_id": user_id, "profile": body.profile, "revision": revision, "updated_at": now()},
            upsert=True,
        )
    except DuplicateKeyError:
        raise HTTPException(409, "The profile has changed, fetch it again")
    return {"saved": True, "revision": revision}


@app.delete("/account/data")
def delete_all_data(user_id: User, expenses: Expenses):
    """Erase everything stored for the signed-in user."""
    # Marked first, so a capture still in progress knows to discard itself.
    erasures(expenses).replace_one(
        {"_id": user_id}, {"_id": user_id, "erased_at": now()}, upsert=True
    )
    profiles(expenses).delete_one({"_id": user_id})
    return {"deleted": expenses.delete_many({"user_id": user_id}).deleted_count}
