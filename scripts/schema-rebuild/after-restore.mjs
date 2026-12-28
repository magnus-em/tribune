// Builds supabase/checks/after_restore.sql: one read-only query (catalog
// lookups only) that lists everything the app code needs from the database,
// each with `ok` / `MISSING` and the repo file that adds it.
//
//   node after-restore.mjs probe <supabase.ts>
//       Prints the query with an empty apply_file column. check-schema-rebuild.sh
//       runs it after every file it applies, to learn which file adds each item.
//   node after-restore.mjs write <supabase.ts> <steps.tsv> <out.sql>
//       steps.tsv: one "<repo file>\t<probe output>" line per applied file, in
//       apply order. Each item's apply_file is the first file after which the
//       probe says ok. Fails if an item is never ok.
//
// The item list: every table and Row column in src/lib/types/supabase.ts, plus
// every table.column the code names in .from() chains (scan-code.mjs); every
// enum value in the types; and the functions, triggers and policy below.
import { readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { parseTypes } from "./types-parse.mjs";
import { scan } from "./scan-code.mjs";

// Not in the types file's Tables/Enums, but the app depends on them.
const FUNCTIONS = [
  "handle_new_user", // creates the profile row on sign-up
  "update_updated_at",
  "is_admin",
  "next_invoice_number",
  "cases_tenant_update_guard",
  "invoices_tenant_insert_guard",
];
// is_admin() must bypass RLS, or the profiles admin policy recurses.
const SECURITY_DEFINER = ["is_admin"];
const TRIGGERS = [
  "auth.users.on_auth_user_created",
  "public.profiles.update_profiles_updated_at",
  "public.cases.update_cases_updated_at",
  "public.cases.cases_tenant_update_guard",
  "public.invoices.invoices_tenant_insert_guard",
];
// The admin read policy on profiles must go through is_admin(), not a subquery
// on profiles (20261207_profiles_admin_policy_no_recursion.sql).
const POLICIES = ["profiles.Admins can read all profiles"];

const KIND_ORDER = ["table", "column", "enum value", "function", "security definer", "trigger", "policy uses is_admin()"];

export function items(typesPath) {
  const types = parseTypes(readFileSync(typesPath, "utf8"));
  const out = new Map();
  const add = (kind, item) => out.set(`${kind}\t${item}`, { kind, item });
  const code = scan(join(dirname(typesPath), "..", ".."));
  for (const t of new Set([...Object.keys(types.tables), ...Object.keys(code)])) {
    add("table", t);
    for (const c of new Set([...(types.tables[t] ?? []), ...Object.keys(code[t] ?? {})])) add("column", `${t}.${c}`);
  }
  for (const [e, vals] of Object.entries(types.enums)) for (const v of vals) add("enum value", `${e}.${v}`);
  for (const f of FUNCTIONS) add("function", f);
  for (const f of SECURITY_DEFINER) add("security definer", f);
  for (const t of TRIGGERS) add("trigger", t);
  for (const p of POLICIES) add("policy uses is_admin()", p);
  return [...out.values()].sort(
    (a, b) => KIND_ORDER.indexOf(a.kind) - KIND_ORDER.indexOf(b.kind) || a.item.localeCompare(b.item),
  );
}

const q = (s) => `'${s.replaceAll("'", "''")}'`;

export function query(list, header = "") {
  const width = Math.max(...list.map((i) => q(i.kind).length));
  const rows = list.map(
    (i) => `  (${(q(i.kind) + ",").padEnd(width + 1)} ${q(i.item)}, ${q(i.file ?? "")})`,
  );
  return `${header}with expected(kind, item, apply_file) as (values
${rows.join(",\n")}
)
select status, kind, item, apply_file from (
select
  case when case e.kind
    when 'table' then exists (
      select 1 from pg_catalog.pg_tables
      where schemaname = 'public' and tablename = e.item)
    when 'column' then exists (
      select 1 from information_schema.columns
      where table_schema = 'public'
        and table_name = split_part(e.item, '.', 1)
        and column_name = split_part(e.item, '.', 2))
    when 'enum value' then exists (
      select 1 from pg_catalog.pg_enum v
      join pg_catalog.pg_type t on t.oid = v.enumtypid
      join pg_catalog.pg_namespace n on n.oid = t.typnamespace
      where n.nspname = 'public'
        and t.typname = split_part(e.item, '.', 1)
        and v.enumlabel = split_part(e.item, '.', 2))
    when 'function' then exists (
      select 1 from pg_catalog.pg_proc p
      join pg_catalog.pg_namespace n on n.oid = p.pronamespace
      where n.nspname = 'public' and p.proname = e.item)
    when 'security definer' then exists (
      select 1 from pg_catalog.pg_proc p
      join pg_catalog.pg_namespace n on n.oid = p.pronamespace
      where n.nspname = 'public' and p.proname = e.item and p.prosecdef)
    when 'trigger' then exists (
      select 1 from pg_catalog.pg_trigger g
      join pg_catalog.pg_class c on c.oid = g.tgrelid
      join pg_catalog.pg_namespace n on n.oid = c.relnamespace
      where not g.tgisinternal and g.tgenabled <> 'D'
        and n.nspname = split_part(e.item, '.', 1)
        and c.relname = split_part(e.item, '.', 2)
        and g.tgname = split_part(e.item, '.', 3))
    when 'policy uses is_admin()' then exists (
      select 1 from pg_catalog.pg_policies p
      where p.schemaname = 'public'
        and p.tablename = split_part(e.item, '.', 1)
        and p.policyname = substr(e.item, length(split_part(e.item, '.', 1)) + 2)
        and p.qual like '%is_admin()%'
        and p.qual not like '%FROM profiles%')
  end then 'ok' else 'MISSING' end as status,
  e.kind, e.item, e.apply_file
from expected e
) checked
order by status = 'ok', apply_file, kind, item;
`;
}

const HEADER = `-- After-restore schema check. READ-ONLY: one SELECT over the system catalogs.
-- No writes, no table rows, no PII. Generated by
-- scripts/schema-rebuild/after-restore.mjs; regenerate with
-- \`scripts/check-schema-rebuild.sh --write-after-restore\`, never by hand.
--
-- Use (ops/SETUP.md, Part A, first item): Supabase -> SQL Editor -> paste this
-- whole file -> Run. One row per thing the app code needs. MISSING rows come
-- first. For each MISSING row, paste and run the file in apply_file (whole file,
-- in filename order), then run this check again until every row is ok.
-- If a MISSING row names supabase/schema.sql, don't run schema.sql on an
-- existing database: note the row in ops/ESCALATIONS.md for the loop instead.
--
-- apply_file is the first repo file after which a rebuild from the repo has
-- the item (scripts/check-schema-rebuild.sh proves every row is ok on a full
-- rebuild, and that leaving out the guard migrations reports their rows).

`;

const [mode, typesPath, stepsPath, outPath] = process.argv.slice(2);
if (mode === "probe") {
  process.stdout.write(query(items(typesPath)));
} else if (mode === "write") {
  const list = items(typesPath);
  const okAfter = new Map(); // "kind\titem" -> first file
  for (const line of readFileSync(stepsPath, "utf8").split("\n").filter(Boolean)) {
    const [file, result] = line.split("\t");
    for (const row of readFileSync(result, "utf8").split("\n").filter(Boolean)) {
      const [status, kind, item] = row.split("|");
      const key = `${kind}\t${item}`;
      if (status === "ok" && !okAfter.has(key)) okAfter.set(key, file);
    }
  }
  const never = list.filter((i) => !okAfter.has(`${i.kind}\t${i.item}`));
  if (never.length) {
    for (const i of never) console.log(`  never ok  ${i.kind} ${i.item}`);
    process.exit(1);
  }
  for (const i of list) i.file = okAfter.get(`${i.kind}\t${i.item}`);
  writeFileSync(outPath, query(list, HEADER));
} else {
  console.error("usage: after-restore.mjs probe <supabase.ts> | write <supabase.ts> <steps.tsv> <out.sql>");
  process.exit(2);
}
