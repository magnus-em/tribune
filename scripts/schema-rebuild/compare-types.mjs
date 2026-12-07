// Compares the rebuilt database (JSON from check-schema-rebuild.sh) with the
// tables, columns, and enums in src/lib/types/supabase.ts.
// Also checks every table/column the code names in .from() chains
// (scan-code.mjs), since the types file doesn't cover every table.
// Missing from the DB = error (the code expects it). Extra in the DB = warning.
import { readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { scan } from "./scan-code.mjs";

const [dbPath, typesPath] = process.argv.slice(2);
const db = JSON.parse(readFileSync(dbPath, "utf8"));
const src = readFileSync(typesPath, "utf8");

const pub = src.slice(src.indexOf("public: {"), src.indexOf("CompositeTypes"));
const tablesSrc = pub.slice(pub.indexOf("Tables: {"), pub.indexOf("Views: {"));
const enumsSrc = pub.slice(pub.indexOf("Enums: {"));

const types = { tables: {}, enums: {} };
for (const m of tablesSrc.matchAll(/\n {6}(\w+): \{\s*Row: \{([^}]*)\}/g)) {
  types.tables[m[1]] = [...m[2].matchAll(/^\s*(\w+)\??:/gm)].map((c) => c[1]);
}
for (const m of enumsSrc.matchAll(/\n {6}(\w+):([^]*?)(?=\n {6}\w+:|\n {4}\})/g)) {
  types.enums[m[1]] = [...m[2].matchAll(/"([^"]+)"/g)].map((v) => v[1]);
}

let errors = 0;
const err = (s) => { errors++; console.log(`  MISSING  ${s}`); };
const warn = (s) => console.log(`  extra    ${s}`);

for (const [t, cols] of Object.entries(types.tables)) {
  const have = db.tables?.[t];
  if (!have) { err(`table ${t}`); continue; }
  for (const c of cols) if (!have.includes(c)) err(`column ${t}.${c}`);
  for (const c of have) if (!cols.includes(c)) warn(`column ${t}.${c} (not in types)`);
}
for (const t of Object.keys(db.tables ?? {})) if (!types.tables[t]) warn(`table ${t} (not in types)`);

for (const [e, vals] of Object.entries(types.enums)) {
  const have = db.enums?.[e];
  if (!have) { err(`enum ${e}`); continue; }
  for (const v of vals) if (!have.includes(v)) err(`enum value ${e}.${v}`);
  for (const v of have) if (!vals.includes(v)) warn(`enum value ${e}.${v} (not in types)`);
}
for (const e of Object.keys(db.enums ?? {})) if (!types.enums[e]) warn(`enum ${e} (not in types)`);

const srcDir = join(dirname(typesPath), "..", "..");
let codeRefs = 0;
for (const [t, cols] of Object.entries(scan(srcDir))) {
  const have = db.tables?.[t];
  if (!have) { err(`table ${t} (used in code)`); continue; }
  for (const [c, where] of Object.entries(cols)) {
    codeRefs++;
    if (!have.includes(c)) err(`column ${t}.${c} (used in ${[...where][0]})`);
  }
}
console.log(`  code  ${codeRefs} table.column references from .from() chains checked`);

const nTables = Object.keys(types.tables).length;
const nEnums = Object.keys(types.enums).length;
if (nTables === 0 || nEnums === 0) { console.log("  could not parse supabase.ts"); process.exit(1); }
console.log(errors ? `  ${errors} missing` : `  ok    all ${nTables} tables and ${nEnums} enums in the types exist`);
process.exit(errors ? 1 : 0);
