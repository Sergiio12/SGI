#!/usr/bin/env node
// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
/*
 * Tree-sitter based Dart syntax validator (the sandbox has no Dart/Flutter
 * SDK, so this is the closest thing to `dart analyze`'s parser).
 *
 *   node scripts/checks/dartparse.js --all lib test
 *   node scripts/checks/dartparse.js lib/foo.dart lib/bar.dart
 *
 * Needs the optional grammar (see scripts/checks/README.md); set
 * DART_GRAMMAR_DIR to point at any other node_modules that has it.
 *
 * NOTE: with --all every positional argument must be a DIRECTORY.
 */
const fs = require('fs');
const path = require('path');

const ASTGREP = process.env.DART_GRAMMAR_DIR ||
  path.join(__dirname, 'node_modules');

async function main() {
  const args = process.argv.slice(2);
  const all = args.includes('--all');
  const targets = args.filter((a) => a !== '--all');
  if (targets.length === 0) {
    console.error('usage: dartparse.js [--all] <dirs...> | <files...>');
    process.exit(2);
  }
  const files = [];
  for (const target of targets) {
    const stat = fs.statSync(target);
    if (stat.isDirectory()) {
      const walk = (dir) => {
        for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
          const full = path.join(dir, entry.name);
          if (entry.isDirectory()) {
            if (entry.name === '.git' || entry.name === 'build') continue;
            walk(full);
          } else if (entry.name.endsWith('.dart')) {
            files.push(full);
          }
        }
      };
      walk(target);
    } else {
      if (all) {
        console.error('ENOTDIR: ' + target + ' is not a directory (--all takes directories only)');
        process.exit(2);
      }
      files.push(target);
    }
  }

  const { Parser, Language } = require(path.join(ASTGREP, 'web-tree-sitter', 'web-tree-sitter.cjs'));
  await Parser.init({
    locateFile: (name) => path.join(ASTGREP, 'web-tree-sitter', name),
  });
  const dart = await Language.load(
    path.join(ASTGREP, '@plurnk/plumnk-mimetypes-grammar-dart'.replace('plumnk', 'plurnk'), 'dart.wasm'),
  );
  const parser = new Parser();
  parser.setLanguage(dart);

  let bad = 0;
  for (const file of files.sort()) {
    const src = fs.readFileSync(file, 'utf8');
    const tree = parser.parse(src);
    const errors = [];
    const visit = (node) => {
      if (node.type === 'ERROR' || node.isMissing) {
        errors.push(node);
      }
      for (const child of node.children) visit(child);
    };
    visit(tree.rootNode);
    if (errors.length) {
      bad += 1;
      console.log('\n' + file);
      for (const node of errors.slice(0, 6)) {
        const pos = node.startPosition;
        const snippet = src.slice(node.startIndex, Math.min(node.startIndex + 60, node.endIndex + 60));
        console.log('  ERROR @ line ' + (pos.row + 1) + ': "' + snippet.replace(/\n/g, '\\n') + '"');
      }
    }
  }
  console.log('\n' + (files.length - bad) + '/' + files.length + ' files parse cleanly. Errors in ' + bad + ' file(s).');
  process.exit(bad ? 1 : 0);
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
