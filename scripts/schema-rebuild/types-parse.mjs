// Reads tables (with Row columns) and enums (with values) from the hand-kept
// src/lib/types/supabase.ts. Shared by compare-types.mjs and after-restore.mjs.
export function parseTypes(src) {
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
  return types;
}
