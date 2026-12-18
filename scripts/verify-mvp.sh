#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

if [[ $# -gt 2 || ( $# -ne 0 && ( "$1" != "--android" || $# -ne 2 ) ) ]]; then
  echo "Usage: bash scripts/verify-mvp.sh [--android DEVICE_ID]" >&2
  exit 2
fi

scratch=$(mktemp -d "${TMPDIR:-/tmp}/mq-mvp.XXXXXX")
container="makassar-quest-test-${scratch##*.}"
api_pid=
down_pid=
cleanup() {
  if [[ -n "$api_pid" ]]; then kill "$api_pid" 2>/dev/null || true; fi
  if [[ -n "$down_pid" ]]; then kill "$down_pid" 2>/dev/null || true; fi
  docker stop "$container" >/dev/null 2>&1 || true
  rm -rf -- "$scratch"
}
trap cleanup EXIT

database=makassar_quest_test_mvp
password=$(openssl rand -hex 24)
docker run --rm --name "$container" \
  -e POSTGRES_DB="$database" -e POSTGRES_USER=makassar_quest -e POSTGRES_PASSWORD="$password" \
  -p 127.0.0.1::5432 -d postgres:16-alpine >/dev/null
for attempt in $(seq 1 30); do
  if docker exec "$container" pg_isready -h 127.0.0.1 -U makassar_quest -d "$database" >/dev/null 2>&1; then break; fi
  if [[ "$attempt" == 30 ]]; then echo "PostgreSQL did not start." >&2; exit 1; fi
  sleep 1
done

pg_port=$(docker port "$container" 5432/tcp | awk -F: '{print $NF}')
export DATABASE_URL="postgresql://makassar_quest:$password@127.0.0.1:$pg_port/$database"
export HOST=127.0.0.1 NODE_ENV=test DEMO_MODE=true
export DEMO_CHALLENGE_SECRET="$(openssl rand -hex 24)"
export BETTER_AUTH_SECRET="$(openssl rand -hex 24)"
export MQ_MEDIA_DIRECTORY="$scratch/media"
unset GOOGLE_CLIENT_ID GOOGLE_CLIENT_SECRET GEMINI_API_KEY CLOUDINARY_CLOUD_NAME CLOUDINARY_API_KEY CLOUDINARY_API_SECRET
while IFS= read -r name; do
  export "$name=$(openssl rand -hex 24)"
done < <(jq -r '.users[].passwordEnv' docs/demo.seed.json)

bun run db:generate
bun run db:deploy
bun run db:status
bun run db:seed
bun run db:seed
bun run --filter server build

export MQ_COTO_CODE=$(bun -e 'import { demoChallengeCode } from "./packages/db/src/seed-challenge"; console.log(demoChallengeCode(process.env.DEMO_CHALLENGE_SECRET!, new URL(process.env.DATABASE_URL!).pathname, "challenge_exp_coto"));')
export MQ_EXPIRED_CODE=$(bun -e 'import { demoChallengeCode } from "./packages/db/src/seed-challenge"; console.log(demoChallengeCode(process.env.DEMO_CHALLENGE_SECRET!, new URL(process.env.DATABASE_URL!).pathname, "challenge_exp_pisang-ijo"));')

free_port() {
  node -e 'const s = require("net").createServer(); s.listen(0, "127.0.0.1", () => { console.log(s.address().port); s.close(); });'
}

port=$(free_port)
export MQ_SMOKE_API_URL="http://127.0.0.1:$port"
PORT="$port" BETTER_AUTH_URL="$MQ_SMOKE_API_URL" CORS_ORIGIN="$MQ_SMOKE_API_URL" \
  node apps/server/dist/index.mjs >"$scratch/api.log" 2>&1 &
api_pid=$!

wait_api() {
  local url=$1
  local pid=$2
  local log=$3
  for attempt in $(seq 1 25); do
    if curl -fsS "$url/health" >/dev/null 2>&1; then return; fi
    if ! kill -0 "$pid" 2>/dev/null; then break; fi
    sleep 1
  done
  cat "$log" >&2
  return 1
}
wait_api "$MQ_SMOKE_API_URL" "$api_pid" "$scratch/api.log"

if [[ $# -eq 2 ]]; then
  chmod 700 "$scratch"
  jq -n --arg url "http://10.0.2.2:$port" --arg tourist "$DEMO_TOURIST_A_PASSWORD" \
    --arg merchant "$DEMO_MERCHANT_1_PASSWORD" --arg checkin "$MQ_COTO_CODE" \
    '{API_BASE_URL: $url, MQ_TOURIST_TEST_PASSWORD: $tourist, MQ_MERCHANT_TEST_PASSWORD: $merchant, MQ_COTO_CHECKIN_CODE: $checkin}' >"$scratch/android.json"
  (cd apps/native && flutter test --no-pub integration_test/run_mvp.dart -d "$2" --dart-define-from-file="$scratch/android.json")
  exit
fi

docker exec -i "$container" psql -v ON_ERROR_STOP=1 -U makassar_quest -d "$database" <<'SQL'
UPDATE campaign SET quota_total = 1, quota_remaining = 1 WHERE title = 'Voucher Demo Pisang Ijo';
UPDATE checkin_challenge
SET opens_at = now() - interval '2 days', expires_at = now() - interval '1 day'
WHERE experience_id = (SELECT id FROM experience WHERE name LIKE 'Es Pisang Ijo%');
SQL

down_port=$(free_port)
export MQ_SMOKE_DOWN_API_URL="http://127.0.0.1:$down_port"
PORT="$down_port" BETTER_AUTH_URL="$MQ_SMOKE_DOWN_API_URL" CORS_ORIGIN="$MQ_SMOKE_DOWN_API_URL" \
  DATABASE_URL="postgresql://unavailable:unavailable@127.0.0.1:1/$database" \
  node apps/server/dist/index.mjs >"$scratch/down.log" 2>&1 &
down_pid=$!
wait_api "$MQ_SMOKE_DOWN_API_URL" "$down_pid" "$scratch/down.log"
node --experimental-strip-types --test apps/server/test/{foundation,http-validation,product-auth,mvp}.mjs
bun test apps/server/src/modules/ai
