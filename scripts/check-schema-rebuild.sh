#!/usr/bin/env bash
# Proves supabase/schema.sql + supabase/migrations/ rebuild a database the app
# code can use. Runs against a THROWAWAY local Postgres in a temp dir; never
# points at a remote database. See ops/SETUP.md, "Plan B: fresh Supabase project".
#
#   scripts/check-schema-rebuild.sh            # schema.sql, then every migration
#
# Steps: start a temp Postgres 16, load Supabase stand-ins
# (scripts/schema-rebuild/supabase-stubs.sql), apply schema.sql and each
# migration in filename order (one transaction per file), run RLS smoke queries
# as the `authenticated` role, then diff tables/columns/enums against
# src/lib/types/supabase.ts. Exits non-zero on any SQL error, smoke failure, or
# a column/enum value the types (and so the code) expect but the rebuild lacks.
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PG_BIN="${PG_BIN:-/usr/lib/postgresql/16/bin}"
PORT="${PGPORT_REBUILD:-54329}"
WORK="$(mktemp -d)"
DATA="$WORK/data"
FAIL=0

as_pg() {
  if [ "$(id -u)" = "0" ]; then runuser -u postgres -- "$@"; else "$@"; fi
}
cleanup() {
  as_pg "$PG_BIN/pg_ctl" -D "$DATA" -m immediate stop >/dev/null 2>&1 || true
  rm -rf "$WORK"
}
trap cleanup EXIT

[ "$(id -u)" = "0" ] && chown postgres "$WORK"
as_pg "$PG_BIN/initdb" -D "$DATA" -U postgres -A trust >/dev/null || { echo "initdb failed"; exit 2; }
as_pg "$PG_BIN/pg_ctl" -D "$DATA" -l "$WORK/pg.log" -w \
  -o "-p $PORT -k $WORK -c listen_addresses=''" start >/dev/null || { cat "$WORK/pg.log"; exit 2; }

PSQL=("$PG_BIN/psql" -h "$WORK" -p "$PORT" -U postgres -d postgres -X -q -v ON_ERROR_STOP=1)

apply() {
  local f="$1"
  if out="$(as_pg "${PSQL[@]}" -1 -f "$f" 2>&1)"; then
    echo "  ok    ${f#$ROOT/}"
  else
    echo "  FAIL  ${f#$ROOT/}"
    echo "$out" | sed 's/^/        /'
    FAIL=1
  fi
}

echo "== Apply (stubs, schema.sql, migrations in filename order)"
apply "$ROOT/scripts/schema-rebuild/supabase-stubs.sql"
apply "$ROOT/supabase/schema.sql"
for m in $(ls "$ROOT"/supabase/migrations/*.sql | sort); do apply "$m"; done

echo "== RLS smoke (as authenticated: one tenant, one admin)"
SMOKE="$WORK/smoke.sql"
cat > "$SMOKE" <<'SQL'
insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-00000000000a', 'tenant@example.test', '{"full_name":"T"}'),
  ('00000000-0000-0000-0000-00000000000b', 'admin@example.test',  '{"full_name":"A"}');
update public.profiles set is_admin = true where id = '00000000-0000-0000-0000-00000000000b';
insert into public.cases (id, tenant_id, property_address, landlord_name, lease_start_date,
  lease_end_date, move_out_date, deposit_amount_cents, situation_description, statutory_deadline)
values ('00000000-0000-0000-0000-0000000000c1', '00000000-0000-0000-0000-00000000000a',
  'x', 'x', '2026-01-01', '2026-06-30', '2026-06-30', 100000, 'x', '2026-07-21');
do $$
declare who uuid; n int;
begin
  foreach who in array array['00000000-0000-0000-0000-00000000000a'::uuid,
                             '00000000-0000-0000-0000-00000000000b'::uuid] loop
    perform set_config('request.jwt.claim.sub', who::text, true);
    set local role authenticated;
    -- The tenant sees only their own profile; the admin sees both.
    select count(*) into n from public.profiles;
    if n <> (case when who = '00000000-0000-0000-0000-00000000000a' then 1 else 2 end)
      then raise exception 'profiles: % sees % rows', who, n; end if;
    select count(*) into n from public.cases;
    if n <> 1 then raise exception 'cases: % sees % rows', who, n; end if;
    perform count(*) from public.case_messages;
    perform count(*) from public.case_actions;
    perform count(*) from public.case_documents;
    perform count(*) from public.invoices;
    perform public.next_invoice_number();
    reset role;
  end loop;
end $$;
SQL
if out="$(as_pg "${PSQL[@]}" -1 -f "$SMOKE" 2>&1)"; then
  echo "  ok    tenant and admin read every table (tenant: own rows only); next_invoice_number() works"
else
  echo "  FAIL  RLS smoke"; echo "$out" | sed 's/^/        /'; FAIL=1
fi

echo "== Tenant UPDATE guard on cases (20261214_cases_tenant_update_guard.sql)"
GUARD="$WORK/guard.sql"
cat > "$GUARD" <<'SQL'
-- Runs after the RLS smoke, which committed the tenant, admin, and case c1.
-- Case c2 starts at letter 0, intake_submitted.
insert into public.cases (id, tenant_id, property_address, landlord_name, lease_start_date,
  lease_end_date, move_out_date, deposit_amount_cents, amount_withheld_cents,
  situation_description, statutory_deadline)
values ('00000000-0000-0000-0000-0000000000c2', '00000000-0000-0000-0000-00000000000a',
  'x', 'x', '2026-01-01', '2026-06-30', '2026-06-30', 100000, 60000, 'x', '2026-07-21');
create function pg_temp.tenant_try(sql text) returns text language plpgsql as $$
declare n int;
begin
  execute sql; get diagnostics n = row_count;
  return case when n = 1 then 'ok' else 'rows=' || n end;
exception when insufficient_privilege then return 'denied';
end $$;
do $$
declare c text := '00000000-0000-0000-0000-0000000000c2'; r text;
  setter text;
begin
  perform set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-00000000000a', true);
  set local role authenticated;
  -- Allowed: the columns the tenant's own server actions write.
  r := pg_temp.tenant_try(format('update public.cases set landlord_email = %L where id = %L', 'l@example.test', c));
  if r <> 'ok' then raise exception 'tenant landlord_email update: %', r; end if;
  r := pg_temp.tenant_try(format('update public.cases set forwarding_address = %L where id = %L', 'y', c));
  if r <> 'ok' then raise exception 'tenant forwarding_address update: %', r; end if;
  -- Denied: status (other than resolved), letter number, amounts, fee, deadline.
  foreach setter in array array[
    'status = ''awaiting_landlord''',
    'status = ''under_review''',
    'current_letter_number = 1',
    'amount_withheld_cents = 100000',
    'deposit_amount_cents = 200000',
    'deposit_returned_cents = 50000',
    'contingency_pct = 0',
    'statutory_deadline = ''2027-01-01''',
    'tenant_id = ''00000000-0000-0000-0000-00000000000b''',
    'status = ''resolved'', deposit_returned_cents = 100001',
    'status = ''resolved'', current_letter_number = 3'
  ] loop
    r := pg_temp.tenant_try(format('update public.cases set %s where id = %L', setter, c));
    if r <> 'denied' then raise exception 'tenant update "%" was not denied: %', setter, r; end if;
  end loop;
  -- Allowed: reporting a recovery (reportRecovery()).
  r := pg_temp.tenant_try(format('update public.cases set status = ''resolved'', deposit_returned_cents = 90000 where id = %L', c));
  if r <> 'ok' then raise exception 'tenant recovery report: %', r; end if;
  -- Denied once resolved: contact details, and the returned amount again.
  r := pg_temp.tenant_try(format('update public.cases set landlord_email = %L where id = %L', 'z@example.test', c));
  if r <> 'denied' then raise exception 'tenant contact change after resolve: %', r; end if;
  r := pg_temp.tenant_try(format('update public.cases set deposit_returned_cents = 100000 where id = %L', c));
  if r <> 'denied' then raise exception 'tenant second returned-amount change: %', r; end if;
  reset role;

  -- The admin can still change anything.
  perform set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-00000000000b', true);
  set local role authenticated;
  r := pg_temp.tenant_try(format('update public.cases set status = ''awaiting_landlord'', current_letter_number = 1, amount_withheld_cents = 50000 where id = %L', c));
  if r <> 'ok' then raise exception 'admin update: %', r; end if;
  reset role;

  -- The service role (no auth.uid()) can still change anything.
  perform set_config('request.jwt.claim.sub', '', true);
  set local role service_role;
  r := pg_temp.tenant_try(format('update public.cases set current_letter_number = 2, status = ''awaiting_landlord'' where id = %L', c));
  if r <> 'ok' then raise exception 'service-role update: %', r; end if;
  reset role;
end $$;
SQL
if out="$(as_pg "${PSQL[@]}" -1 -f "$GUARD" 2>&1)"; then
  echo "  ok    tenant: contact details + recovery report allowed; status/letter number/amounts/fee/deadline denied; admin and service role unaffected"
else
  echo "  FAIL  tenant UPDATE guard"; echo "$out" | sed 's/^/        /'; FAIL=1
fi

echo "== Diff against src/lib/types/supabase.ts"
DB_JSON="$WORK/db.json"
as_pg "${PSQL[@]}" -At -c "
  select json_build_object(
    'tables', (select json_object_agg(table_name, cols) from (
        select table_name, json_agg(column_name order by column_name) cols
        from information_schema.columns where table_schema = 'public'
        group by table_name) t),
    'enums', (select json_object_agg(typname, vals) from (
        select t.typname, json_agg(e.enumlabel order by e.enumsortorder) vals
        from pg_type t join pg_enum e on e.enumtypid = t.oid
        join pg_namespace n on n.oid = t.typnamespace and n.nspname = 'public'
        group by t.typname) e))" > "$DB_JSON" 2>&1
node "$ROOT/scripts/schema-rebuild/compare-types.mjs" "$DB_JSON" "$ROOT/src/lib/types/supabase.ts" || FAIL=1

echo
if [ "$FAIL" = 0 ]; then echo "PASS: the repo SQL rebuilds a schema the code can use."; else echo "FAIL: see above."; fi
exit "$FAIL"
