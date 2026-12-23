#!/usr/bin/env node
// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
/*
 * Validates every localization reference in lib/ against the generated
 * AppLocalizations API (the sandbox has no gen-l10n, so the generated files
 * in lib/l10n are the contract).
 *
 *   node scripts/checks/check_l10n_keys.js [repoRoot]
 *
 * Reports:
 *   UNDEFINED  l10n.foo / AppLocalizations.of(...).foo / currentLocalizations().foo
 *              where foo is not part of the generated API.
 *   NO-IMPORT  a file that names AppLocalizations (or lookupAppLocalizations)
 *              without importing app_localizations.dart.
 */
const fs = require('fs');
const path = require('path');

const root = process.argv[2] || path.resolve(__dirname, '..', '..');
const libDir = path.join(root, 'lib');
const generated = path.join(libDir, 'l10n', 'app_localizations.dart');

const api = new Set();
const gen = fs.readFileSync(generated, 'utf8');
for (const m of gen.matchAll(/\bString\s+get\s+(\w+)\s*;/g)) api.add(m[1]);
for (const m of gen.matchAll(/\bString\s+(\w+)\s*\(/g)) api.add(m[1]);
api.add('localeName');

const files = [];
const walk = (dir) => {
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      if (entry.name === 'l10n') continue;
      walk(full);
    } else if (entry.name.endsWith('.dart')) {
      files.push(full);
    }
  }
};
walk(libDir);

let refs = 0;
const problems = [];
for (const file of files.sort()) {
  const src = fs.readFileSync(file, 'utf8');
  const rel = path.relative(root, file);
  const hasImport = /import\s+['"][^'"]*app_localizations\.dart['"]/.test(src);
  const needsImport = /\bAppLocalizations\b|lookupAppLocalizations\s*\(/.test(src);
  if (needsImport && !hasImport) problems.push('NO-IMPORT ' + rel + ' (uses AppLocalizations without importing it)');

  const patterns = [
    /(?<![\w$.])l10n\.(\w+)/g,
    /AppLocalizations\.of\([^)]*\)\.(\w+)/g,
    /currentLocalizations\(\)\.(\w+)/g,
  ];
  for (const re of patterns) {
    for (const m of src.matchAll(re)) {
      refs += 1;
      if (!api.has(m[1])) {
        const line = src.slice(0, m.index).split('\n').length;
        problems.push('UNDEFINED ' + rel + ':' + line + ' -> .' + m[1]);
      }
    }
  }
}

for (const p of problems) console.log(p);
console.log('\nChecked ' + refs + ' localization references; ' + problems.length +
  ' problem(s). (API has ' + api.size + ' members)');
process.exit(problems.length ? 1 : 0);
