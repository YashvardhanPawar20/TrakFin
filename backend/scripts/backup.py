"""Write every document to standard output, or put a backup back.

Usage, from backend/:
  python -m scripts.backup > backup.jsonl.gz
  python -m scripts.backup restore < backup.jsonl.gz
Restoring adds what is missing and never changes or deletes what is there.
"""
import gzip
import sys

from bson import json_util
from pymongo.errors import DuplicateKeyError

from main import get_collection


def dump(db, out) -> int:
    count = 0
    with gzip.open(out, "wt", encoding="utf-8") as file:
        for name in sorted(db.list_collection_names()):
            for doc in db[name].find():
                row = {"collection": name, "doc": doc}
                file.write(json_util.dumps(row, json_options=json_util.CANONICAL_JSON_OPTIONS) + "\n")
                count += 1
    return count


def restore(db, source) -> int:
    count = 0
    with gzip.open(source, "rt", encoding="utf-8") as file:
        for line in file:
            row = json_util.loads(line)
            try:
                db[row["collection"]].insert_one(row["doc"])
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
