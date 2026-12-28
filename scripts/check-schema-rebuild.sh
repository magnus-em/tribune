#!/usr/bin/env bash
# Proves supabase/schema.sql + supabase/migrations/ rebuild a database the app
# code can use. Runs against a THROWAWAY local Postgres in a temp dir; never
# points at a remote database. See ops/SETUP.md, "Plan B: fresh Supabase project".
#
#   scripts/check-schema-rebuild.sh            # schema.sql, then every migration
#   scripts/check-schema-rebuild.sh --write-after-restore
#       # also rewrites supabase/checks/after_restore.sql from the rebuild
#
# Steps: start a temp Postgres 16, load Supabase stand-ins
# (scripts/schema-rebuild/supabase-stubs.sql), apply schema.sql and each
# migration in filename order (one transaction per file), run RLS smoke queries
# as the `authenticated` role, then diff tables/columns/enums against
# src/lib/types/supabase.ts. Exits non-zero on any SQL error, smoke failure, or
# a column/enum value the types (and so the code) expect but the rebuild lacks.
# Last, proves supabase/checks/after_restore.sql: it is current (regenerated
# from this rebuild), read-only, all `ok` on the full rebuild, and reports
# exactly the guard migrations' rows MISSING on a rebuild without them.
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PG_BIN="${PG_BIN:-/usr/lib/postgresql/16/bin}"
PORT="${PGPORT_REBUILD:-54329}"
WORK="$(mktemp -d)"
WRITE_AFTER_RESTORE=0
[ "${1:-}" = "--write-after-restore" ] && WRITE_AFTER_RESTORE=1
AFTER_RESTORE="$ROOT/supabase/checks/after_restore.sql"
DATA="$WORK/data"
FAIL=0

as_pg() {
  if [ "$(id -u)" = "0" ]; then runuser -u postgres -- "$@"; else "$@"; fi
}
cleanup() {
  as_pg "$PG_BIN/pg_ctl" -D "$DATA" -m immediate stop >/dev/null 2>&1 || true
  [ -n "${KEEP_WORK:-}" ] && echo "kept $WORK" || rm -rf "$WORK"
}
trap cleanup EXIT

[ "$(id -u)" = "0" ] && chown postgres "$WORK"
as_pg "$PG_BIN/initdb" -D "$DATA" -U postgres -A trust >/dev/null || { echo "initdb failed"; exit 2; }
as_pg "$PG_BIN/pg_ctl" -D "$DATA" -l "$WORK/pg.log" -w \
  -o "-p $PORT -k $WORK -c listen_addresses=''" start >/dev/null || { cat "$WORK/pg.log"; exit 2; }

PSQL=("$PG_BIN/psql" -h "$WORK" -p "$PORT" -U postgres -d postgres -X -q -v ON_ERROR_STOP=1)
# Same, but every transaction is read-only: proves after_restore.sql writes nothing.
psql_ro() { local db="$1"; shift
  as_pg env PGOPTIONS="-c default_transaction_read_only=on" \
    "$PG_BIN/psql" -h "$WORK" -p "$PORT" -U postgres -d "$db" -X -q -v ON_ERROR_STOP=1 -At -F'|' "$@"; }

PROBE="$WORK/probe.sql"
STEPS="$WORK/steps.tsv"
: > "$STEPS"
node "$ROOT/scripts/schema-rebuild/after-restore.mjs" probe "$ROOT/src/lib/types/supabase.ts" > "$PROBE" \
  || { echo "after-restore probe generation failed"; exit 2; }

# After each repo file, record which after-restore items exist (that file's
# apply_file attribution). Stubs aren't a repo file Magnus would apply.
apply() {
  local f="$1" n
  if out="$(as_pg "${PSQL[@]}" -1 -f "$f" 2>&1)"; then
    echo "  ok    ${f#$ROOT/}"
    if [ "${f#$ROOT/scripts/}" = "$f" ]; then
      n="$(wc -l < "$STEPS")"
      psql_ro postgres -f "$PROBE" > "$WORK/probe-$n.txt" 2>&1 || { echo "  FAIL  probe after ${f#$ROOT/}"; FAIL=1; }
      printf '%s\t%s\n' "${f#$ROOT/}" "$WORK/probe-$n.txt" >> "$STEPS"
    fi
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

echo "== Tenant INSERT guard on invoices (20261221_invoices_tenant_insert_guard.sql)"
INV="$WORK/invoice-guard.sql"
cat > "$INV" <<'SQL'
-- Runs after the earlier sections, which committed the tenant (a), admin (b),
-- and cases c1, c2. Case c3: the tenant's, deposit $1,000, $600 withheld, 15%.
-- Case c4 belongs to the admin user (stands in for another tenant's case).
insert into public.cases (id, tenant_id, property_address, landlord_name, lease_start_date,
  lease_end_date, move_out_date, deposit_amount_cents, amount_withheld_cents,
  contingency_pct, situation_description, statutory_deadline)
values
  ('00000000-0000-0000-0000-0000000000c3', '00000000-0000-0000-0000-00000000000a',
   'x', 'x', '2026-01-01', '2026-06-30', '2026-06-30', 100000, 60000, 15, 'x', '2026-07-21'),
  ('00000000-0000-0000-0000-0000000000c4', '00000000-0000-0000-0000-00000000000b',
   'x', 'x', '2026-01-01', '2026-06-30', '2026-06-30', 100000, 60000, 15, 'x', '2026-07-21');
update public.cases set status = 'resolved', deposit_returned_cents = 70000
  where id = '00000000-0000-0000-0000-0000000000c4';
create function pg_temp.try(sql text) returns text language plpgsql as $$
declare n int;
begin
  execute sql; get diagnostics n = row_count;
  return case when n = 1 then 'ok' else 'rows=' || n end;
exception when insufficient_privilege then return 'denied';
end $$;
-- The exact insert reportRecovery() makes (fee 4500, pending, today + 7),
-- optionally with one more column set (extra_col = extra_val).
create function pg_temp.ins(case_id text, num text, amount int default 4500,
  extra_col text default null, extra_val text default null) returns text
language plpgsql as $$
begin
  return pg_temp.try(format(
    'insert into public.invoices (case_id, invoice_number, amount_cents, status, due_date%s) '
    'values (%L, %L, %s, ''pending'', current_date + 7%s)',
    coalesce(', ' || extra_col, ''), case_id, num, amount, coalesce(', ' || extra_val, '')));
end $$;
do $$
declare c3 text := '00000000-0000-0000-0000-0000000000c3';
  c4 text := '00000000-0000-0000-0000-0000000000c4'; r text;
begin
  perform set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-00000000000a', true);
  set local role authenticated;
  -- Denied before the case is resolved.
  r := pg_temp.ins(c3, 'T-0');
  if r <> 'denied' then raise exception 'tenant invoice on unresolved case: %', r; end if;
  -- Recover $300 of the $600 withheld (fee 15% = $45.00).
  r := pg_temp.try(format('update public.cases set status = ''resolved'', deposit_returned_cents = 70000 where id = %L', c3));
  if r <> 'ok' then raise exception 'tenant recovery report: %', r; end if;
  -- Denied: wrong amount, non-pending status, payment fields, due date, someone else's case.
  r := pg_temp.ins(c3, 'T-1', 4501);
  if r <> 'denied' then raise exception 'tenant invoice wrong amount: %', r; end if;
  r := pg_temp.ins(c3, 'T-2', 0);
  if r <> 'denied' then raise exception 'tenant invoice zero amount: %', r; end if;
  r := pg_temp.try(format('insert into public.invoices (case_id, invoice_number, amount_cents, status, due_date) values (%L, %L, 4500, %L, current_date + 7)', c3, 'T-3', 'paid'));
  if r <> 'denied' then raise exception 'tenant invoice status paid: %', r; end if;
  r := pg_temp.try(format('insert into public.invoices (case_id, invoice_number, amount_cents, status, due_date) values (%L, %L, 4500, %L, current_date + 7)', c3, 'T-4', 'waived'));
  if r <> 'denied' then raise exception 'tenant invoice status waived: %', r; end if;
  r := pg_temp.ins(c3, 'T-5', 4500, 'paid_at', 'now()');
  if r <> 'denied' then raise exception 'tenant invoice paid_at: %', r; end if;
  r := pg_temp.ins(c3, 'T-6', 4500, 'payment_method', '''venmo''');
  if r <> 'denied' then raise exception 'tenant invoice payment_method: %', r; end if;
  r := pg_temp.ins(c3, 'T-7', 4500, 'notes', '''x''');
  if r <> 'denied' then raise exception 'tenant invoice notes: %', r; end if;
  r := pg_temp.try(format('insert into public.invoices (case_id, invoice_number, amount_cents, status, due_date) values (%L, %L, 4500, %L, current_date + 365)', c3, 'T-8', 'pending'));
  if r <> 'denied' then raise exception 'tenant invoice far due date: %', r; end if;
  r := pg_temp.try(format('insert into public.invoices (case_id, invoice_number, amount_cents, status, due_date) values (%L, %L, 4500, %L, current_date)', c3, 'T-9', 'pending'));
  if r <> 'denied' then raise exception 'tenant invoice due today: %', r; end if;
  r := pg_temp.ins(c4, 'T-10');
  if r <> 'denied' then raise exception 'tenant invoice on another tenant''s case: %', r; end if;
  -- Allowed: the action's exact insert.
  r := pg_temp.ins(c3, 'T-11');
  if r <> 'ok' then raise exception 'tenant reportRecovery() invoice: %', r; end if;
  -- Denied: a second invoice on the same case.
  r := pg_temp.ins(c3, 'T-12');
  if r <> 'denied' then raise exception 'tenant second invoice: %', r; end if;
  reset role;

  -- The admin is unaffected: any amount/status, and a second invoice.
  perform set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-00000000000b', true);
  set local role authenticated;
  r := pg_temp.try(format('insert into public.invoices (case_id, invoice_number, amount_cents, status, due_date, paid_at) values (%L, %L, 1, %L, current_date, now())', c3, 'A-1', 'paid'));
  if r <> 'ok' then raise exception 'admin invoice insert: %', r; end if;
  reset role;

  -- The service role (no auth.uid()) is unaffected.
  perform set_config('request.jwt.claim.sub', '', true);
  set local role service_role;
  r := pg_temp.try(format('insert into public.invoices (case_id, invoice_number, amount_cents, status, due_date) values (%L, %L, 99, %L, current_date)', c4, 'S-1', 'waived'));
  if r <> 'ok' then raise exception 'service-role invoice insert: %', r; end if;
  reset role;
end $$;
SQL
if out="$(as_pg "${PSQL[@]}" -1 -f "$INV" 2>&1)"; then
  echo "  ok    tenant: reportRecovery()'s invoice allowed; wrong amount/status/payment fields/due date, unresolved case, other's case, second invoice denied; admin and service role unaffected"
else
  echo "  FAIL  invoice INSERT guard"; echo "$out" | sed 's/^/        /'; FAIL=1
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

echo "== After-restore check (supabase/checks/after_restore.sql)"
GEN="$WORK/after_restore.sql"
if node "$ROOT/scripts/schema-rebuild/after-restore.mjs" write "$ROOT/src/lib/types/supabase.ts" "$STEPS" "$GEN"; then
  if [ "$WRITE_AFTER_RESTORE" = 1 ]; then
    mkdir -p "$(dirname "$AFTER_RESTORE")"; cp "$GEN" "$AFTER_RESTORE"
    echo "  wrote supabase/checks/after_restore.sql"
  fi
  if diff -u "$AFTER_RESTORE" "$GEN" > "$WORK/ar.diff" 2>&1; then
    echo "  ok    current (matches what this rebuild generates)"
  else
    echo "  FAIL  stale: run scripts/check-schema-rebuild.sh --write-after-restore"
    head -40 "$WORK/ar.diff" | sed 's/^/        /'; FAIL=1
  fi
else
  echo "  FAIL  generating after_restore.sql"; FAIL=1
fi

if [ -f "$AFTER_RESTORE" ]; then
  # Full rebuild: every row ok, in a read-only session.
  if out="$(psql_ro postgres -f "$AFTER_RESTORE" 2>&1)"; then
    total="$(printf '%s\n' "$out" | grep -c .)"
    missing="$(printf '%s\n' "$out" | grep -v '^ok|' | grep -c .)"
    if [ "$total" -gt 0 ] && [ "$missing" = 0 ]; then
      echo "  ok    full rebuild: all $total rows ok (read-only session)"
    else
      echo "  FAIL  full rebuild: $missing of $total rows not ok"
      printf '%s\n' "$out" | grep -v '^ok|' | sed 's/^/        /'; FAIL=1
    fi
  else
    echo "  FAIL  after_restore.sql errored (read-only session)"; echo "$out" | sed 's/^/        /'; FAIL=1
  fi

  # A database like the paused one may be: everything up to 20261207, neither
  # guard migration. The check must report exactly the guards' rows MISSING,
  # each naming its file.
  LEFT_OUT="supabase/migrations/20261214_cases_tenant_update_guard.sql supabase/migrations/20261221_invoices_tenant_insert_guard.sql"
  as_pg "${PSQL[@]}" -c "create database partial" >/dev/null
  pfail=0
  for f in "$ROOT/scripts/schema-rebuild/supabase-stubs.sql" "$ROOT/supabase/schema.sql" \
           $(ls "$ROOT"/supabase/migrations/*.sql | sort); do
    case " $LEFT_OUT " in *" ${f#$ROOT/} "*) continue ;; esac
    as_pg "$PG_BIN/psql" -h "$WORK" -p "$PORT" -U postgres -d partial -X -q -v ON_ERROR_STOP=1 -1 -f "$f" >/dev/null 2>&1 \
      || { echo "  FAIL  partial rebuild: ${f#$ROOT/}"; pfail=1; }
  done
  if out="$(psql_ro partial -f "$AFTER_RESTORE" 2>&1)" && [ "$pfail" = 0 ]; then
    got="$(printf '%s\n' "$out" | grep '^MISSING|' | sort)"
    want="$(grep -E "^  \('[^']+', +'[^']+', '($(echo $LEFT_OUT | tr ' ' '|'))'\)" "$AFTER_RESTORE" \
      | sed -E "s/^  \('([^']+)', +'([^']+)', '([^']+)'\),?$/MISSING|\1|\2|\3/" | sort)"
    if [ -n "$want" ] && [ "$got" = "$want" ]; then
      echo "  ok    without the two guard migrations: exactly their $(printf '%s\n' "$want" | grep -c .) rows MISSING, each naming its file"
      printf '%s\n' "$got" | sed 's/^/          /'
    else
      echo "  FAIL  without the guard migrations, MISSING rows differ"
      echo "        expected:"; printf '%s\n' "$want" | sed 's/^/          /'
      echo "        got:"; printf '%s\n' "$got" | sed 's/^/          /'; FAIL=1
    fi
  else
    echo "  FAIL  partial rebuild check"; echo "$out" | sed 's/^/        /'; FAIL=1
  fi
fi

echo
if [ "$FAIL" = 0 ]; then echo "PASS: the repo SQL rebuilds a schema the code can use."; else echo "FAIL: see above."; fi
exit "$FAIL"
