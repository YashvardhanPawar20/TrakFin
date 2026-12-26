"""Write every document to standard output, or put a backup back.

Usage, from backend/:
  python -m scripts.backup > backup.gz
  python -m scripts.backup restore < backup.gz
Restoring adds what is missing and never changes or deletes what is there.
Data that someone has erased since the backup stays erased.

Each line is one document as base64 BSON: unlike JSON, that brings back exactly
what was stored, whatever a profile contains.
"""
import gzip
import sys
from base64 import b64decode, b64encode

import bson
from bson.codec_options import CodecOptions
from pymongo.errors import DuplicateKeyError

from main import erasures, get_collection, now

OPTIONS = CodecOptions(tz_aware=True)


def dump(db, out) -> int:
    count = 0
    with gzip.open(out, "wb") as file:
        def write(row):
            file.write(b64encode(bson.encode(row)) + b"\n")

        write({"taken_at": now()})
        for name in sorted(db.list_collection_names()):
            for doc in db[name].find():
                write({"collection": name, "doc": doc})
                count += 1
    return count


def restore(db, source) -> int:
    count = 0
    with gzip.open(source, "rb") as file:
        rows = (bson.decode(b64decode(line), OPTIONS) for line in file)
        taken_at = next(rows)["taken_at"]
        erased = {
            e["_id"] for e in erasures(db.expenses).find({"erased_at": {"$gte": taken_at}})
        }
        for row in rows:
            name, doc = row["collection"], row["doc"]
            owner = doc["_id"] if name == "profiles" else doc.get("user_id")
            if owner is not None and owner in erased:
                continue
            try:
                db[name].insert_one(doc)
                count += 1
            except DuplicateKeyError:
                pass
    return count


if __name__ == "__main__":
    database = get_collection().database
    if sys.argv[1:] == ["restore"]:
        print(f"Restored {restore(database, sys.stdin.buffer)} documents")
    elif len(sys.argv) == 1:
        dump(database, sys.stdout.buffer)
    else:
        sys.exit(__doc__)
