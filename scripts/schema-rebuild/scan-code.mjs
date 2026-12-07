// Lists the tables and columns the app code names in Supabase query-builder
// calls: .from("t") followed by .select("a, b"), .insert({ a: … }),
// .update({ a: … }), .eq("a", …) and friends. Heuristic (regex, not a parser):
// it reads only literal strings and top-level object keys written inline.
import { readFileSync, readdirSync, statSync } from "node:fs";
import { join } from "node:path";

function walk(dir, out = []) {
  for (const n of readdirSync(dir)) {
    const p = join(dir, n);
    if (statSync(p).isDirectory()) walk(p, out);
    else if (/\.(ts|tsx)$/.test(n) && !/\.test\.tsx?$/.test(n)) out.push(p);
  }
  return out;
}

function topLevelKeys(s, start) {
  // s[start] === "{"; return keys at depth 1 and the end index.
  const keys = [];
  let depth = 0, i = start, token = "";
  for (; i < s.length; i++) {
    const ch = s[i];
    if (ch === "{" || ch === "[" || ch === "(") { depth++; continue; }
    if (ch === "}" || ch === "]" || ch === ")") { depth--; if (depth === 0) break; continue; }
    if (depth !== 1) continue;
    const m = /^[\s,]*(\w+)\s*(:|,|\n|$)/.exec(s.slice(i, i + 80));
    if (m && (i === start + 1 || /[,{\n]/.test(s[i - 1]) || /\s/.test(s[i - 1]))) {
      if (m[1] !== token) { keys.push(m[1]); token = m[1]; }
      i += m[0].length - 1;
      // skip to next comma at depth 1
      let d = 0;
      for (; i < s.length; i++) {
        const c = s[i];
        if (c === "{" || c === "[" || c === "(") d++;
        else if (c === "}" || c === "]" || c === ")") { if (d === 0) { i--; break; } d--; }
        else if (c === "," && d === 0) break;
      }
    }
  }
  return keys;
}

export function scan(srcDir) {
  const used = {};
  const add = (t, c, where) => {
    used[t] ??= {};
    if (c) (used[t][c] ??= new Set()).add(where);
  };
  for (const file of walk(srcDir)) {
    const s = readFileSync(file, "utf8");
    for (const m of s.matchAll(/\.from\(\s*["'](\w+)["']\s*\)/g)) {
      const table = m[1];
      add(table, null);
      // The chain runs until the statement ends (a ; or a blank line).
      const rest = s.slice(m.index + m[0].length);
      // (or at the next .from(, e.g. inside Promise.all([...])).
      const end = rest.search(/;|\n\s*\n|\.from\(|\n\s*\]\)|\n\s*\w+\.storage/);
      const chain = rest.slice(0, end === -1 ? 400 : end);
      const where = `${file.replace(srcDir, "src")}`;
      const sel = /\.select\(\s*(["'`])([^"'`]*)\1/.exec(chain);
      if (sel) {
        for (const raw of sel[2].split(",")) {
          const col = raw.trim();
          if (/^\w+$/.test(col)) add(table, col, where); // skip *, joins, aliases
        }
      }
      for (const f of chain.matchAll(/\.(eq|neq|in|is|gt|gte|lt|lte|order)\(\s*["'](\w+)["']/g)) {
        add(table, f[2], where);
      }
      const w = /\.(insert|update|upsert)\(\s*\{/.exec(chain);
      if (w) {
        const at = m.index + m[0].length + w.index + w[0].length - 1;
        for (const k of topLevelKeys(s, at)) add(table, k, where);
      }
    }
  }
  return used;
}

if (process.argv[1].endsWith("scan-code.mjs")) {
  const used = scan(process.argv[2] ?? "src");
  for (const [t, cols] of Object.entries(used)) console.log(t, Object.keys(cols).sort().join(" "));
}
