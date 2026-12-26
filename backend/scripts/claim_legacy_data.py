"""Give expenses saved before logins existed to one account.

Usage, from backend/:  python -m scripts.claim_legacy_data FIREBASE_UID
Also gives every older expense the id the app needs to edit or delete it.
"""
import sys
from uuid import uuid4

from main import get_collection


def claim(expenses, uid: str) -> int:
    moved = expenses.update_many({"user_id": "demo_user"}, {"$set": {"user_id": uid}})
    for doc in expenses.find({"client_id": {"$exists": False}}, {"_id": 1}):
        expenses.update_one({"_id": doc["_id"]}, {"$set": {"client_id": str(uuid4())}})
    return moved.modified_count


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    print(f"Moved {claim(get_collection(), sys.argv[1])} expenses")
