#!/usr/bin/env bash
# Saves the whole database to this server and keeps the last 14 copies.
set -euo pipefail

umask 077
folder=/var/backups/trakfin
file=$folder/trakfin-$(date -u +%F).jsonl.gz
docker exec trakfin-api-1 python -m scripts.backup > "$file.part"
gzip -t "$file.part"
mv "$file.part" "$file"
find "$folder" -name 'trakfin-*.jsonl.gz' | sort -r | tail -n +15 | xargs -r rm --
echo "Saved $file ($(zcat "$file" | wc -l) documents)"
