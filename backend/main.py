from fastapi import FastAPI
from pymongo import MongoClient
from dotenv import load_dotenv
from pathlib import Path
import os

from schemas.expense import ExpenseCreate
from datetime import datetime

import certifi

import firebase_admin
from firebase_admin import credentials, auth

from fastapi import Depends, HTTPException, Header
from fastapi import UploadFile, File
from services.llm_service import process_audio_file
import shutil
import tempfile

cred = credentials.Certificate("firebase_key.json")
firebase_admin.initialize_app(cred)

# 👇 Explicit path to .env
env_path = Path(__file__).parent / ".env"
load_dotenv(dotenv_path=env_path)

MONGO_URI = os.getenv("MONGODB_URI")
DB_NAME = os.getenv("DB_NAME")

if not MONGO_URI or not DB_NAME:
    raise RuntimeError("Environment variables not loaded properly")

client = MongoClient(
    MONGO_URI,
    tls=True,
    tlsCAFile=certifi.where()
)
db = client[DB_NAME]

def verify_firebase_token(authorization: str = Header(...)):
    if not authorization.startswith("Bearer "):
        raise HTTPException(status_code=401, detail="Invalid auth header")

    token = authorization.split(" ")[1]

    try:
        decoded_token = auth.verify_id_token(token)
        return decoded_token["uid"]
    except Exception:
        raise HTTPException(status_code=401, detail="Invalid or expired token")

app = FastAPI()

@app.get("/health")
def health():
    return {
        "status": "ok",
        "db": "connected"
    }

@app.post("/expenses")
def create_expense(
    expense: ExpenseCreate,
    user_id: str = Depends(verify_firebase_token)
):
    data = expense.dict()
    data["user_id"] = user_id
    data["created_at"] = datetime.utcnow()
    data["updated_at"] = datetime.utcnow()

    db.expenses.insert_one(data)
    return {"message": "expense saved"}

@app.post("/capture/voice")
async def capture_voice(
    file: UploadFile = File(...),
):
    # Save UploadFile to a temp file
    with tempfile.NamedTemporaryFile(delete=False, suffix=".m4a") as tmp:
        shutil.copyfileobj(file.file, tmp)
        tmp_path = tmp.name
    
    # Process with Gemini
    result = process_audio_file(tmp_path)
    
    # Cleanup temp file
    os.remove(tmp_path)
    
    # Save to MongoDB (anonymous/demo user for now)
    expense_doc = {
        "user_id": "demo_user",  # Will be replaced with real auth later
        "title": result.get("title", "Voice Capture"),
        "amount": result.get("amount", 0),
        "category": result.get("category", "Uncategorized"),
        "merchant": result.get("merchant", ""),
        "raw_text": result.get("raw_text", ""),
        "transaction_type": result.get("transaction_type", "expense"),
        "paid_by": result.get("paid_by"),
        "related_note": result.get("related_note"),
        "source": "voice",
        "created_at": datetime.utcnow(),
        "updated_at": datetime.utcnow(),
    }
    
    inserted = db.expenses.insert_one(expense_doc)
    
    # Return result with sync confirmation and MongoDB ID
    result["synced"] = True
    result["mongo_id"] = str(inserted.inserted_id)
    return result


@app.delete("/expenses/{title}")
def delete_expense(title: str):
    """Delete an expense by title (since we don't have proper ID sync yet)"""
    result = db.expenses.delete_one({"title": title})
    
    if result.deleted_count > 0:
        return {"message": "Expense deleted", "deleted": True}
    else:
        return {"message": "Expense not found", "deleted": False}


@app.get("/expenses")
def get_expenses(user_id: str = Depends(verify_firebase_token)):
    """Fetch all expenses for a user - used for syncing on new device login"""
    from bson import ObjectId
    
    expenses = list(db.expenses.find({"user_id": user_id}).sort("created_at", -1))
    
    # Convert ObjectId to string for JSON serialization
    for expense in expenses:
        expense["_id"] = str(expense["_id"])
        if "created_at" in expense:
            expense["created_at"] = expense["created_at"].isoformat()
        if "updated_at" in expense:
            expense["updated_at"] = expense["updated_at"].isoformat()
    
    return {"expenses": expenses, "count": len(expenses)}


@app.get("/expenses/demo")
def get_demo_expenses():
    """Fetch demo user expenses (for voice captures without auth)"""
    from bson import ObjectId
    
    expenses = list(db.expenses.find({"user_id": "demo_user"}).sort("created_at", -1).limit(50))
    
    for expense in expenses:
        expense["_id"] = str(expense["_id"])
        if "created_at" in expense:
            expense["created_at"] = expense["created_at"].isoformat()
        if "updated_at" in expense:
            expense["updated_at"] = expense["updated_at"].isoformat()
    
    return {"expenses": expenses, "count": len(expenses)}
