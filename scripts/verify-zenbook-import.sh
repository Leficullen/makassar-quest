#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
container="mq-zenbook-import-test-$$"
cleanup() { docker rm -f "$container" >/dev/null 2>&1 || true; }
trap cleanup EXIT
docker run --rm --name "$container" -e POSTGRES_DB=makassar_quest_dev -e POSTGRES_USER=mqtest -e POSTGRES_PASSWORD=localtest -p 127.0.0.1::5432 -d postgres:16-alpine >/dev/null
for i in $(seq 1 30); do
  if docker exec "$container" pg_isready -U mqtest -d makassar_quest_dev >/dev/null 2>&1; then break; fi
  sleep 1
done
port=$(docker port "$container" 5432/tcp | awk -F: '{print $NF}')
export DATABASE_URL="postgresql://mqtest:localtest@127.0.0.1:$port/makassar_quest_dev" NODE_ENV=test
bun run db:deploy >/dev/null
export DEMO_MODE=true DEMO_CHALLENGE_SECRET=01234567890123456789012345678901
while IFS= read -r name; do export "$name=localtestpassword123"; done < <(jq -r '.users[].passwordEnv' docs/demo.seed.json)
bun run db:seed >/dev/null
before=$(docker exec "$container" psql -U mqtest -d makassar_quest_dev -Atc 'SELECT (SELECT count(*) FROM "user"), (SELECT count(*) FROM voucher), (SELECT count(*) FROM memory), (SELECT count(*) FROM passport_stamp), (SELECT sum(quota_remaining) FROM campaign);')
if bun packages/db/src/import-catalog.ts --zenbook >/dev/null 2>&1; then echo 'missing target confirmation accepted' >&2; exit 1; fi
export MQ_IMPORT_TARGET=ZENBOOK_MAKASSAR_QUEST_DEV
output=$(bun packages/db/src/import-catalog.ts --zenbook)
[[ "$output" == *'"create":19,"update":0,"skip":0,"review":0'* ]]
[[ $(docker exec "$container" psql -U mqtest -d makassar_quest_dev -Atc 'SELECT count(*) FROM experience WHERE NOT is_demo;') == 0 ]]
bun packages/db/src/import-catalog.ts --zenbook --apply | tail -1
output=$(bun packages/db/src/import-catalog.ts --zenbook --apply)
[[ "$output" == *'"create":0,"update":0,"skip":19,"review":0'* ]]
[[ $(docker exec "$container" psql -U mqtest -d makassar_quest_dev -Atc 'SELECT count(*) FROM experience WHERE NOT is_demo;') == 19 ]]
after=$(docker exec "$container" psql -U mqtest -d makassar_quest_dev -Atc 'SELECT (SELECT count(*) FROM "user"), (SELECT count(*) FROM voucher), (SELECT count(*) FROM memory), (SELECT count(*) FROM passport_stamp), (SELECT sum(quota_remaining) FROM campaign);')
[[ "$before" == "$after" ]]
docker exec "$container" psql -U mqtest -d makassar_quest_dev -c "UPDATE experience SET description='conflict' WHERE name='Coto Paraikatte';" >/dev/null
if bun packages/db/src/import-catalog.ts --zenbook --apply >/dev/null 2>&1; then echo 'conflict was not rejected' >&2; exit 1; fi
echo 'Zenbook mode: target confirmation, dry-run, import, repeat, preservation, conflict rejection passed.'
