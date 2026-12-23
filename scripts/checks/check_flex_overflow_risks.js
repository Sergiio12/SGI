#!/usr/bin/env node
// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
/*
 * Row overflow risk: a bare Text next to a Spacer.
 *
 *   Row(children: [Icon(...), Text(label), const Spacer(), Switch(...)])
 *
 * `Text` is greedy: it asks for the width its string needs. A `Spacer` only
 * gets what is left. So as soon as the label is longer than the free space —
 * a longer translation, a bigger OS font scale, a narrower window — the Row
 * overflows and Flutter paints the black-and-yellow stripes over the trailing
 * control. Wrapping the Text in Flexible (or Expanded) removes the risk: the
 * text is then measured against the space available and wraps or ellipsizes
 * instead of claiming the whole row.
 *
 * This bit was measured on 2026-10-19: 33 Rows had the pattern. 31 were
 * wrapped in Flexible; the two that remain are short fixed labels inside a row
 * that is already width-bounded, and they are allowed by MAX_ALLOWED so the
 * count cannot grow back.
 *
 * Usage:
 *   node scripts/checks/check_flex_overflow_risks.js
 *   node scripts/checks/check_flex_overflow_risks.js --list
 *   node scripts/checks/check_flex_overflow_risks.js --selftest
 */
const fs = require('fs');
const path = require('path');

const REPO_ROOT = path.resolve(__dirname, '..', '..');
const LIB = path.join(REPO_ROOT, 'lib');
const GRAMMAR_DIR =
  process.env.DART_GRAMMAR_DIR || path.join(__dirname, 'node_modules');

/** Rows that are accepted today. It must never grow. */
const MAX_ALLOWED = 1;

const ALLOWED = [
  // Short, fixed labels ("Inbox", "Quick capture") in a row whose width is
  // already constrained by the inbox card.
  'lib/screen/inbox/inbox_screen.dart:499',
];

let Parser;
let Language;

async function loadParser() {
  ({ Parser, Language } = require(
    path.join(GRAMMAR_DIR, 'web-tree-sitter', 'web-tree-sitter.cjs'),
  ));
  await Parser.init({
    locateFile: (name) => path.join(GRAMMAR_DIR, 'web-tree-sitter', name),
  });
  const dart = await Language.load(
    path.join(
      GRAMMAR_DIR,
      '@plurnk/plurnk-mimetypes-grammar-dart',
      'dart.wasm',
    ),
  );
  const parser = new Parser();
  parser.setLanguage(dart);
  return parser;
}

function dartFiles(dir, out = []) {
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) dartFiles(full, out);
    else if (entry.name.endsWith('.dart')) out.push(full);
  }
  return out;
}

/** Logical children of a `children: [...]` list: identifier + selector pairs. */
function listItems(listNode) {
  const nodes = listNode.namedChildren.filter(
    (child) => !['[', ']', ','].includes(child.type),
  );
  const items = [];
  for (let i = 0; i < nodes.length; i++) {
    const node = nodes[i];
    if (node.type !== 'identifier' && node.type !== 'const_object_expression') {
      continue;
    }
    let text = node.text;
    if (nodes[i + 1] && nodes[i + 1].type === 'selector') {
      text += nodes[i + 1].text;
      i++;
    }
    items.push({ name: node.text, text });
  }
  return items;
}

/**
 * Finds `Row` widgets that mix a bare `Text` with a `Spacer`.
 *
 * Returns `[{ file, line, texts }]`.
 */
function findRisks(parser, chunks) {
  const found = [];
  for (const { file, source } of chunks) {
    const tree = parser.parse(source);
    const lineOf = (node) =>
      source.slice(0, node.startIndex).split('\n').length;
    const visit = (node) => {
      if (node.type === 'identifier' && node.text === 'Row') {
        const selector = node.nextSibling;
        const argumentPart =
          selector &&
          selector.namedChildren.find((c) => c.type === 'argument_part');
        const args =
          argumentPart &&
          argumentPart.namedChildren.find((c) => c.type === 'arguments');
        const childrenArg =
          args &&
          args.namedChildren.find(
            (c) => c.type === 'named_argument' && c.text.startsWith('children:'),
          );
        const list =
          childrenArg &&
          childrenArg.namedChildren.find((c) => c.type === 'list_literal');
        if (list) {
          const items = listItems(list);
          const hasSpacer = items.some(
            (i) => i.name === 'Spacer' || i.name.startsWith('const Spacer'),
          );
          const bare = items.filter(
            (i) =>
              (i.name === 'Text' || i.name === 'RichText') &&
              !i.text.includes('overflow:') &&
              !i.text.includes('maxLines:'),
          );
          if (hasSpacer && bare.length > 0) {
            found.push({
              file: path.relative(REPO_ROOT, file).split(path.sep).join('/'),
              line: lineOf(node),
              texts: bare.length,
            });
          }
        }
      }
      for (let i = 0; i < node.childCount; i++) visit(node.child(i));
    };
    visit(tree.rootNode);
  }
  return found;
}

async function runChecks() {
  const parser = await loadParser();
  const chunks = dartFiles(LIB).map((file) => ({
    file,
    source: fs.readFileSync(file, 'utf8'),
  }));
  return findRisks(parser, chunks);
}

async function selftest() {
  const parser = await loadParser();
  const risky = [
    'Widget build() => Row(children: [',
    "  Icon(Icons.add),",
    '  Text(label),',
    '  const Spacer(),',
    '  Switch(value: true),',
    ']);',
  ].join('\n');
  const safe = [
    'Widget build() => Row(children: [',
    "  Icon(Icons.add),",
    '  Flexible(child: Text(label)),',
    '  const Spacer(),',
    '  Switch(value: true),',
    ']);',
  ].join('\n');
  const withoutSpacer = 'Widget build() => Row(children: [Text(label)]);';
  const found = findRisks(parser, [
    { file: path.join(LIB, 'risky.dart'), source: risky },
    { file: path.join(LIB, 'safe.dart'), source: safe },
    { file: path.join(LIB, 'plain.dart'), source: withoutSpacer },
  ]);
  const failures = [];
  if (found.length !== 1) {
    failures.push(`expected 1 risk, found ${found.length}`);
  }
  if (found[0] && !found[0].file.endsWith('risky.dart')) {
    failures.push(`wrong file reported: ${found[0].file}`);
  }
  if (failures.length) {
    console.log('selftest FAILED');
    for (const failure of failures) console.log('  - ' + failure);
    return 1;
  }
  console.log('selftest OK (bare Text + Spacer detected, Flexible and plain Rows spared)');
  return 0;
}

async function main() {
  const args = process.argv.slice(2);
  if (args.includes('--selftest')) return selftest();

  const risks = await runChecks();
  const allowed = new Set(ALLOWED);
  const key = (r) => `${r.file}:${r.line}`;
  const unexpected = risks.filter((r) => !allowed.has(key(r)));

  if (args.includes('--list') || unexpected.length) {
    for (const r of risks) {
      const mark = allowed.has(key(r)) ? ' (allowed)' : '';
      console.log(`  ${key(r)}  ${r.texts} bare Text next to a Spacer${mark}`);
    }
  }

  console.log(
    `Flex overflow risks: ${risks.length} row(s) with a bare Text next to a ` +
      `Spacer (allowed ${MAX_ALLOWED}).`,
  );
  if (unexpected.length > 0) {
    console.log(
      `Flex overflow risks: ${unexpected.length} new row(s); wrap the Text in ` +
        'Flexible/Expanded, or add the location to ALLOWED with a reason.',
    );
    return 1;
  }
  console.log('Flex overflow risks: OK');
  return 0;
}

main().then(
  (code) => process.exit(code),
  (error) => {
    console.error(error);
    process.exit(2);
  },
);
