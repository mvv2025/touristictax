#!/usr/bin/env bash
# Disposable GitHub-hosted CI only. No hosted Supabase credentials or links.
set -euo pipefail
[[ "${GITHUB_ACTIONS:-}" == true && "${RUNNER_ENVIRONMENT:-}" == github-hosted ]] || { echo "Refusing to run outside a GitHub-hosted runner"; exit 1; }
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
command -v supabase >/dev/null
command -v psql >/dev/null
command -v docker >/dev/null
unset SUPABASE_ACCESS_TOKEN SUPABASE_DB_PASSWORD SUPABASE_PROJECT_ID DATABASE_URL PGHOST PGPORT PGUSER PGDATABASE PGSERVICE PGSERVICEFILE PGOPTIONS PGPASSFILE PGPASSWORD
work="$(mktemp -d)"
cd "$work"
supabase init
# Unique workspace. No linked project; never use db push or --linked.
test ! -f supabase/.temp/project-ref
supabase migration new f1_security_baseline
shopt -s nullglob
migrations=(supabase/migrations/*_f1_security_baseline.sql)
[[ "${#migrations[@]}" == 1 ]]
cp "$root/db/f1-security-baseline.sql" "${migrations[0]}"
# Register cleanup before start so partially started local containers are stopped too.
trap 'supabase stop --no-backup >/dev/null 2>&1 || true; cd /; rm -rf -- "$work"' EXIT
supabase start
# Default local PostgreSQL port from the generated config. All test traffic is loopback.
# These are the publicly documented default local-only credentials, NOT hosted secrets.
export PGPASSWORD=postgres
psql -X --no-password -h 127.0.0.1 -p 54322 -U postgres -d postgres -v ON_ERROR_STOP=1 -c "select 1 from public.tt_tenants limit 0"
psql -X --no-password -h 127.0.0.1 -p 54322 -U postgres -d postgres -v ON_ERROR_STOP=1 -f "$root/db/tests/f1-isolation.sql"
unset PGPASSWORD
echo "F1 isolation SQL completed successfully."
