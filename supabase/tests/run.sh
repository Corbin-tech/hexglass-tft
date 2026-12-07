#!/usr/bin/env bash
# Applies the migrations to a throwaway Postgres and runs the access-rule tests.
# Needs Docker. Usage: supabase/tests/run.sh
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
name="hexglass-supabase-test-$$"
docker run -d --rm --name "$name" -e POSTGRES_PASSWORD=test postgres:16-alpine >/dev/null
trap 'docker rm -f "$name" >/dev/null 2>&1 || true' EXIT
until docker exec "$name" psql -U postgres -h 127.0.0.1 -c 'select 1' >/dev/null 2>&1; do sleep 0.5; done
run() { docker exec -i "$name" psql -U postgres -v ON_ERROR_STOP=1 -q -f - < "$1"; }
run "$here/00_supabase_stub.sql"
# An account that exists before the migration, to exercise the profile backfill.
docker exec "$name" psql -U postgres -q -c "insert into auth.users (id) values ('00000000-0000-0000-0000-00000000000a')"
for m in "$here"/../migrations/*.sql; do run "$m"; done
run "$here/10_access_rules.sql"
