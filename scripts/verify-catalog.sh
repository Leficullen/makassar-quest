#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
scratch=$(mktemp -d "${TMPDIR:-/tmp}/mq-catalog.XXXXXX")
container="mq-dataset-test-$$"
api_pid=
cleanup() { if [[ -n "$api_pid" ]]; then kill "$api_pid" 2>/dev/null || true; fi; docker rm -f "$container" >/dev/null 2>&1 || true; rm -rf -- "$scratch"; }
trap cleanup EXIT
docker run --rm --name "$container" -e POSTGRES_DB=makassar_quest_test_catalog -e POSTGRES_USER=mqtest -e POSTGRES_PASSWORD=localtest -p 127.0.0.1::5432 -d postgres:16-alpine >/dev/null
for i in $(seq 1 30); do if docker exec "$container" pg_isready -U mqtest -d makassar_quest_test_catalog >/dev/null 2>&1; then break; fi; sleep 1; done
port=$(docker port "$container" 5432/tcp | awk -F: '{print $NF}')
export DATABASE_URL="postgresql://mqtest:localtest@127.0.0.1:$port/makassar_quest_test_catalog" NODE_ENV=test
bun run db:deploy >/dev/null
export DEMO_MODE=true DEMO_CHALLENGE_SECRET=01234567890123456789012345678901
while IFS= read -r name; do export "$name=localtestpassword123"; done < <(jq -r '.users[].passwordEnv' docs/demo.seed.json)
bun run db:seed >/dev/null
before=$(docker exec "$container" psql -U mqtest -d makassar_quest_test_catalog -Atc "select (select count(*) from \"user\"), (select sum(quota_remaining) from campaign), (select count(*) from voucher), (select count(*) from memory), (select count(*) from passport_stamp);")
for args in '' '--apply' '--apply' '--all' '--all --apply' '--all --apply'; do
  bun packages/db/src/import-catalog.ts $args | tail -1
done
docker exec "$container" psql -U mqtest -d makassar_quest_test_catalog -Atc 'select (select count(*) from experience), (select count(*) from collectible), (select count(*) from merchant), (select count(*) from campaign);'

bun packages/db/src/import-sample-offers.ts | tail -1
bun packages/db/src/import-sample-offers.ts --apply | tail -1
bun packages/db/src/import-sample-offers.ts --apply | tail -1
after=$(docker exec "$container" psql -U mqtest -d makassar_quest_test_catalog -Atc "select (select count(*) from \"user\"), (select sum(quota_remaining) from campaign where title in ('Camilan Pesisir','Bingkisan Arunika','Miniatur Kapal','Koleksi Kriya')), (select count(*) from voucher), (select count(*) from memory), (select count(*) from passport_stamp);")
[[ "$before" == "$after" ]]
echo "Preserved users, existing campaign quotas, vouchers, memories, stamps: $after"
docker exec "$container" psql -U mqtest -d makassar_quest_test_catalog -Atc 'select (select count(*) from merchant), (select count(*) from campaign);'

bun run --filter server build >/dev/null
api_port=$(node -e 'const s=require("net").createServer();s.listen(0,"127.0.0.1",()=>{console.log(s.address().port);s.close()})')
export BETTER_AUTH_SECRET=01234567890123456789012345678901 BETTER_AUTH_URL="http://127.0.0.1:$api_port" CORS_ORIGIN="http://127.0.0.1:$api_port" PORT="$api_port" HOST=127.0.0.1
node apps/server/dist/index.mjs >$scratch/api.log 2>&1 & api_pid=$!
for i in $(seq 1 30); do if curl -fsS "http://127.0.0.1:$api_port/health" >/dev/null 2>&1; then break; fi; sleep 1; done
curl -fsS "http://127.0.0.1:$api_port/api/v1/experiences?limit=50" > $scratch/catalog.json
first_real_id=$(python3 -c 'import json,sys; print(next(x["id"] for x in json.load(open(sys.argv[1]))["items"] if not x["isDemo"]))' "$scratch/catalog.json")
curl -fsS -D "$scratch/places.headers" "http://127.0.0.1:$api_port/api/v1/experiences/$first_real_id/place-photos" > "$scratch/places.json"
python3 - "$scratch" <<'PY3'
import json, sys
from pathlib import Path
scratch = Path(sys.argv[1])
assert json.loads((scratch / 'places.json').read_text()) == {'items': []}
assert 'no-store' in (scratch / 'places.headers').read_text().lower()
print('Places: unverified listing returns no photos with no-store')
PY3
curl -fsS -H 'Content-Type: application/json' -d '{"location":{"latitude":-5.15683,"longitude":119.43638}}' "http://127.0.0.1:$api_port/api/v1/discovery" > $scratch/discovery.json
curl -fsS "http://127.0.0.1:$api_port/api/v1/rewards" > $scratch/rewards.json
python3 - "$scratch" <<'PY2'
import json, sys
scratch=sys.argv[1]
catalog=json.load(open(scratch + '/catalog.json'))['items']
discovery=json.load(open(scratch + '/discovery.json'))['items']
rewards=json.load(open(scratch + '/rewards.json'))['items']
assert len(catalog)==43 and sum(not x['isDemo'] for x in catalog)==31
assert sum(x.get('provenance') is not None for x in catalog)==31
assert len(discovery)>0 and all(not x['experience']['isDemo'] for x in discovery)
assert len(rewards)==6 and all(x['isDemo'] for x in rewards)
print('API: 43 catalog, 31 real provenance, discovery real only, 6 sample rewards')
PY2
rm -f $scratch/catalog.json $scratch/discovery.json $scratch/rewards.json $scratch/api.log
