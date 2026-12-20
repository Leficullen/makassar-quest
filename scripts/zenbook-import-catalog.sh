#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ $# -gt 1 || ( $# -eq 1 && "$1" != "--apply" ) ]]; then
  echo 'Gunakan: bash scripts/zenbook-import-catalog.sh [--apply]' >&2; exit 1
fi
container=makassar-quest-db-1
backup="${HOME}/makassar-quest-backup/sebelum-import.dump"
if [[ ! -s "$backup" ]] || ! docker exec -i "$container" pg_restore --list < "$backup" >/dev/null; then
  echo 'Backup tidak ditemukan atau tidak dapat dibaca.' >&2; exit 1
fi
[[ "$(docker exec "$container" printenv POSTGRES_DB)" == makassar_quest_dev ]] || { echo 'Database container tidak cocok.' >&2; exit 1; }
[[ "$(docker exec "$container" printenv POSTGRES_USER)" == makassar_quest ]] || { echo 'User database container tidak cocok.' >&2; exit 1; }
binding=$(docker port "$container" 5432/tcp)
[[ "$binding" =~ ^127\.0\.0\.1:([0-9]+)$ ]] || { echo 'Port database harus terikat hanya pada 127.0.0.1.' >&2; exit 1; }
export MQ_PG_PORT="${BASH_REMATCH[1]}"
export MQ_PG_PASSWORD="$(docker exec "$container" printenv POSTGRES_PASSWORD)"
[[ -n "$MQ_PG_PASSWORD" ]] || { echo 'Password database tidak tersedia di container.' >&2; exit 1; }
export DATABASE_URL="$(python3 -c 'import os, urllib.parse; print("postgresql://makassar_quest:" + urllib.parse.quote(os.environ["MQ_PG_PASSWORD"], safe="") + "@127.0.0.1:" + os.environ["MQ_PG_PORT"] + "/makassar_quest_dev")')"
unset MQ_PG_PASSWORD MQ_PG_PORT
export MQ_IMPORT_TARGET=ZENBOOK_MAKASSAR_QUEST_DEV
echo 'Target: container makassar-quest-db-1 / database makassar_quest_dev.'
echo 'Backup berhasil dibaca; lakukan restore uji terpisah untuk verifikasi pemulihan penuh.'
if [[ $# -eq 1 ]]; then
  bun packages/db/src/import-catalog.ts --zenbook --apply
else
  bun packages/db/src/import-catalog.ts --zenbook
fi
