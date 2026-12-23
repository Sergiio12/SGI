#!/usr/bin/env node
// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
/*
 * Unbounded flex children: the two layouts that make Flutter throw or paint
 * overflow stripes before anything else in the app gets a chance to look right.
 *
 *  A. A `Column` that is a direct child of a `Row`
 *
 *       Row(children: [Icon(...), Column(children: [Text(title), Text(sub)])])
 *
 *     A Column asks its children how wide they want to be, and a Text answers
 *     "as wide as my string". The Row, in turn, gives that child unbounded
 *     width. The moment the title is longer than the space left by the icon,
 *     the row overflows. Wrapping the Column in Expanded/Flexible gives it a
 *     bound; when the text already fitted, the drawing does not change.
 *
 *  B. A scroll view that is a direct child of a `Column`
 *
 *       Column(children: [Header(), ListView(...)])       // throws
 *
 *     A ListView wants all the height it can get and a Column offers it an
 *     unbounded height, so the framework raises
 *     "Vertical viewport was given unbounded height". Either it gets a height
 *     (`Expanded`) or it stops scrolling on its own (`shrinkWrap: true`,
 *     the usual choice for a short list inside a page that already scrolls).
 *     `SingleChildScrollView` is exempt: it sizes itself to its child.
 *
 * Measured on 2026-10-19: 6 real cases of A and 0 of B. All six fixed with
 * Expanded. The two lines in ALLOWED are Columns holding a fixed-size icon and
 * a short label, where the widget that must shrink is the Expanded next to
 * them.
 *
 * Usage:
 *   node scripts/checks/check_unbounded_flex.js
 *   node scripts/checks/check_unbounded_flex.js --list
 *   node scripts/checks/check_unbounded_flex.js --selftest
 */
const fs = require('fs');
const path = require('path');

const REPO_ROOT = path.resolve(__dirname, '..', '..');
const LIB = path.join(REPO_ROOT, 'lib');
const GRAMMAR_DIR =
  process.env.DART_GRAMMAR_DIR || path.join(__dirname, 'node_modules');

const MAX_ALLOWED = 2;

const ALLOWED = [
  // Calendar month header. The month title (the one that grows with the locale
  // and the font scale) is the child wrapped in Expanded; this Column only
  // holds the "next month" chevron and a short "today" label, so it maintains a
  // bounded intrinsic width. Wrapping it too would make it compete with the
  // Expanded title and move both.
  'lib/screen/calendar/calendar_screen.dart:426',
  // Task agenda header. The Column is the fixed-width time gutter; the day
  // headers that must shrink are the Expanded child next to it.
  'lib/screen/tasks/task_agenda_view.dart:245',
];

const HARD_SCROLL = new Set([
  'ListView',
  'GridView',
  'CustomScrollView',
  'PageView',
  'ReorderableListView',
  'NestedScrollView',
]);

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

/**
 * Logical children of the `children: [...]` argument of a widget call.
 *
 * Returns `[{ name, text }]` where `name` is the constructor name and `text`
 * is the whole expression, including chained selectors (`.builder`) and the
 * argument list, so `shrinkWrap: true` is visible.
 */
function childrenOf(node, siblings) {
  const selector = siblings[0];
  if (!selector || selector.type !== 'selector') return null;
  const argumentPart = selector.namedChildren.find(
    (c) => c.type === 'argument_part',
  );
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
  if (!list) return null;

  const nodes = list.namedChildren.filter(
    (c) => !['[', ']', ','].includes(c.type),
  );
  const items = [];
  for (let i = 0; i < nodes.length; i++) {
    const head = nodes[i];
    if (head.type !== 'identifier' && head.type !== 'const_object_expression') {
      continue;
    }
    let text = head.text;
    for (let j = i + 1; j < nodes.length; j++) {
      if (nodes[j].type !== 'selector') break;
      text += nodes[j].text;
      i = j;
    }
    items.push({ name: head.text, text });
  }
  return items;
}

function findRisks(parser, chunks) {
  const found = [];
  for (const { file, source } of chunks) {
    const tree = parser.parse(source);
    const lineOf = (node) =>
      source.slice(0, node.startIndex).split('\n').length;
    const visit = (node, siblings) => {
      if (node.type === 'identifier') {
        const kids = childrenOf(node, siblings);
        if (kids) {
          const relative = path.relative(REPO_ROOT, file).split(path.sep).join('/');
          if (node.text === 'Row') {
            for (const item of kids) {
              if (item.name === 'Column') {
                found.push({ rule: 'column-in-row', file: relative, line: lineOf(node) });
              }
            }
          }
          if (node.text === 'Column') {
            for (const item of kids) {
              const isScroll =
                HARD_SCROLL.has(item.name) ||
                [...HARD_SCROLL].some((s) => item.text.startsWith(`${s}.`));
              if (isScroll && !item.text.includes('shrinkWrap: true')) {
                found.push({ rule: 'scroll-in-column', file: relative, line: lineOf(node) });
              }
            }
          }
        }
      }
      const nextSiblings = [];
      for (let i = 0; i < node.childCount; i++) nextSiblings.push(node.child(i));
      for (let i = 0; i < node.childCount; i++) {
        visit(node.child(i), nextSiblings.slice(i + 1));
      }
    };
    visit(tree.rootNode, []);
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
  const riskyColumn = [
    'Widget build() => Row(children: [',
    '  Icon(Icons.add),',
    '  Column(children: [Text(title)]),',
    ']);',
  ].join('\n');
  const safeColumn = [
    'Widget build() => Row(children: [',
    '  Icon(Icons.add),',
    '  Expanded(child: Column(children: [Text(title)])),',
    ']);',
  ].join('\n');
  const riskyScroll = [
    'Widget build() => Column(children: [',
    '  Header(),',
    '  ListView.builder(itemCount: 3, itemBuilder: (c, i) => Row()),',
    ']);',
  ].join('\n');
  const safeScroll = [
    'Widget build() => Column(children: [',
    '  Header(),',
    '  ListView(shrinkWrap: true, children: []),',
    '  SingleChildScrollView(child: Text(x)),',
    ']);',
  ].join('\n');
  const found = findRisks(parser, [
    { file: path.join(LIB, 'a_risky_column.dart'), source: riskyColumn },
    { file: path.join(LIB, 'b_safe_column.dart'), source: safeColumn },
    { file: path.join(LIB, 'c_risky_scroll.dart'), source: riskyScroll },
    { file: path.join(LIB, 'd_safe_scroll.dart'), source: safeScroll },
  ]);
  const failures = [];
  if (found.length !== 2) failures.push(`expected 2 findings, got ${found.length}`);
  const files = found.map((f) => path.basename(f.file));
  if (!files.includes('a_risky_column.dart')) failures.push('missed Column in Row');
  if (!files.includes('c_risky_scroll.dart')) failures.push('missed scroll in Column');
  if (files.includes('b_safe_column.dart')) failures.push('false positive on Expanded');
  if (files.includes('d_safe_scroll.dart')) failures.push('false positive on shrinkWrap/SingleChildScrollView');
  if (failures.length) {
    console.log('selftest FAILED');
    for (const failure of failures) console.log('  - ' + failure);
    return 1;
  }
  console.log('selftest OK (Column-in-Row and scroll-in-Column found; Expanded, shrinkWrap and SingleChildScrollView spared)');
  return 0;
}

async function main() {
  const args = process.argv.slice(2);
  if (args.includes('--selftest')) return selftest();

  const risks = await runChecks();
  const allowed = new Set(ALLOWED);
  const unexpected = risks.filter((r) => !allowed.has(`${r.file}:${r.line}`));

  if (args.includes('--list') || unexpected.length) {
    for (const r of risks) {
      const mark = allowed.has(`${r.file}:${r.line}`) ? ' (allowed)' : '';
      console.log(`  ${r.file}:${r.line}  [${r.rule}]${mark}`);
    }
  }

  console.log(
    `Unbounded flex children: ${risks.length} risk(s) (allowed ${MAX_ALLOWED}).`,
  );
  if (unexpected.length > 0) {
    console.log(
      `Unbounded flex children: ${unexpected.length} new risk(s); wrap in ` +
        'Expanded/Flexible, add shrinkWrap: true, or allow the location with a reason.',
    );
    return 1;
  }
  console.log('Unbounded flex children: OK');
  return 0;
}

main().then(
  (code) => process.exit(code),
  (error) => {
    console.error(error);
    process.exit(2);
  },
);
