#!/usr/bin/env node
// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
/*
 * check_build_context_async.js — heuristic detector for the
 * `use_build_context_synchronously` bug class.
 *
 * Why it matters
 * ---------------
 * Using a BuildContext after an `await` can crash (the widget may be
 * unmounted) and is flagged by `flutter analyze` as an error-level lint in
 * `flutter_lints`. This sandbox has no Dart/Flutter SDK, so CI cannot tell us;
 * this tree-sitter pass gives the same signal from the AST.
 *
 * What it reports
 * ---------------
 * Inside a method of a `State<...>` subclass (or any class that receives a
 * `BuildContext`), a use of `context` or a `setState` call that happens after
 * an `await` without an intervening `mounted` guard:
 *
 *     final x = await load();          // await seen
 *     Navigator.of(context).pop();     // <- reported
 *     setState(() {});                 // <- reported
 *
 *     final x = await load();
 *     if (!mounted) return;            // guard resets the flag
 *     Navigator.of(context).pop();     // not reported
 *     setState(() {});                 // not reported
 *
 * `setState` after an `await` is the same crash one step later: the widget may
 * have been disposed while the sheet or the network call was open, and the
 * framework throws "setState() called after dispose()".
 *
 * The same rule applies to the body of `WidgetsBinding.instance
 * .addPostFrameCallback(...)` inside a State: the callback runs after the
 * frame, and by then the widget may be gone (popped in the same frame). A
 * callback that calls `setState` or touches `context` before `mounted` is
 * reported with kind `postFrame`.
 *
 * Usage:
 *     node scripts/checks/check_build_context_async.js lib
 *     node scripts/checks/check_build_context_async.js lib --strict   # exit 1 on findings
 *
 * It is a heuristic: it does not resolve types, so it can miss cases where the
 * receiver is a BuildContext named differently, and it can report a `context`
 * that is provably still mounted. Treat the output as a review list.
 */
const fs = require('fs');
const path = require('path');

const ASTGREP = process.env.DART_GRAMMAR_DIR || path.join(__dirname, 'node_modules');

function walkDirs(target, out) {
  const stat = fs.statSync(target);
  if (stat.isDirectory()) {
    for (const entry of fs.readdirSync(target, { withFileTypes: true })) {
      if (entry.name === '.git' || entry.name === 'build' || entry.name === 'node_modules') continue;
      walkDirs(path.join(target, entry.name), out);
    }
  } else if (target.endsWith('.dart')) {
    out.push(target);
  }
}

function text(node) {
  return node.text;
}

/** True when the identifier is used as a receiver/argument, not as a name. */
function isContextUse(node, parent) {
  if (!parent) return false;
  // `context.foo`, `context.push(...)`
  if (parent.type === 'selector' || parent.type === 'unconditional_assignable_selector') return true;
  // passed as an argument: `Theme.of(context)`
  if (parent.type === 'argument' || parent.type === 'arguments') return true;
  // `context!` or similar wrappers
  if (parent.type === 'postfix_expression' || parent.type === 'conditional_expression') return true;
  return false;
}

/** `context.mounted` is a guard, not a use. */
function isMountedGuard(node) {
  const parent = node.parent;
  if (!parent) return false;
  if (parent.type === 'selector' && /^\.mounted\b/.test(parent.text)) return true;
  if (parent.type === 'unconditional_assignable_selector' && parent.text === '.mounted') return true;
  return false;
}

function analyzeFile(src, tree, file) {
  const findings = [];

  const visitClass = (classNode) => {
    const superclass = classNode.namedChildren.find((c) => c.type === 'superclass');
    const superName = superclass ? superclass.namedChildren.find((c) => c.type === 'type_identifier') : null;
    const isStateClass = superName && superName.text === 'State';
    const classText = classNode.text;

    const hasContextParam = /BuildContext\s+\w+/.test(classText);

    if (!isStateClass && !hasContextParam) return;

    let IS_POST_FRAME = false;
    const inspectBody = (bodyNode, postFrame = false) => {
      IS_POST_FRAME = postFrame;
      const state = { awaitSeen: postFrame };
      const report = (node, kind) => {
        const pos = node.startPosition;
        findings.push({
          file,
          line: pos.row + 1,
          kind,
          snippet: src.split('\n')[pos.row].trim().slice(0, 100),
        });
      };

      // Ordered walk: the children of an `await` expression are evaluated
      // BEFORE the await completes, so they must not inherit the flag.
      const walk = (node) => {
        if (node.type === 'await_expression') {
          for (const child of node.namedChildren) walk(child);
          state.awaitSeen = true;
          return;
        }
        if (node.type === 'identifier' && node.text === 'mounted') {
          state.awaitSeen = false;
          return;
        }
        if (
          node.type === 'identifier' &&
          node.text === 'context' &&
          isMountedGuard(node)
        ) {
          state.awaitSeen = false;
          return;
        }
        if (
          state.awaitSeen &&
          node.type === 'identifier' &&
          node.text === 'context' &&
          isContextUse(node, node.parent)
        ) {
          report(node, IS_POST_FRAME ? 'postFrame context' : 'context');
          state.awaitSeen = false;
          return;
        }
        if (
          state.awaitSeen &&
          node.type === 'identifier' &&
          node.text === 'setState' &&
          node.parent &&
          (node.parent.type === 'expression_statement' ||
            node.parent.type === 'if_statement')
        ) {
          report(node, IS_POST_FRAME ? 'postFrame setState' : 'setState');
          state.awaitSeen = false;
          return;
        }
        for (const child of node.namedChildren) walk(child);
      };
      walk(bodyNode);
    };

    // In this grammar an invocation is a chain of `selector`s, not a
    // `method_invocation` node: the call is an `expression_statement` whose
    // text contains `.addPostFrameCallback(` and whose argument wraps a
    // `function_expression` with a `block` body.
    const findDescendant = (node, type) => {
      if (node.type === type) return node;
      for (const child of node.namedChildren) {
        const found = findDescendant(child, type);
        if (found) return found;
      }
      return null;
    };

    const scanPostFrameCallbacks = (root) => {
      const visitNode = (node) => {
        if (
          node.type === 'expression_statement' &&
          /\.addPostFrameCallback\s*\(/.test(node.text)
        ) {
          const closure = findDescendant(node, 'function_expression');
          const block = closure && findDescendant(closure, 'block');
          if (block) inspectBody(block, true);
        }
        for (const child of node.namedChildren) visitNode(child);
      };
      visitNode(root);
    };

    for (const body of classNode.namedChildren) {
      if (body.type !== 'class_body') continue;
      // In this grammar the `function_body` is a SIBLING of `method_signature`
      // inside `class_body`, not a child of it: pair them as they appear.
      let lastSignature = null;
      for (const member of body.children) {
        if (member.type === 'method_signature') {
          lastSignature = member;
          continue;
        }
        if (member.type !== 'function_body' || !lastSignature) continue;
        const block = member.namedChildren.find((c) => c.type === 'block');
        // `async` is an anonymous child next to the body.
        const isAsync = member.children.some((c) => c.type === 'async' || c.text === 'async');
        lastSignature = null;
        if (!block || !isAsync) continue;
        inspectBody(block);
      }
      if (isStateClass) scanPostFrameCallbacks(body);
    }
  };

  const visit = (node) => {
    if (node.type === 'class_definition') visitClass(node);
    for (const child of node.namedChildren) visit(child);
  };
  visit(tree.rootNode);
  return findings;
}

async function main() {
  const args = process.argv.slice(2);
  const strict = args.includes('--strict');
  const targets = args.filter((a) => a !== '--strict');
  if (targets.length === 0) {
    console.error('usage: check_build_context_async.js [--strict] <dirs...>');
    process.exit(2);
  }

  const { Parser, Language } = require(path.join(ASTGREP, 'web-tree-sitter', 'web-tree-sitter.cjs'));
  await Parser.init({ locateFile: (name) => path.join(ASTGREP, 'web-tree-sitter', name) });
  const dart = await Language.load(path.join(ASTGREP, '@plurnk/plurnk-mimetypes-grammar-dart', 'dart.wasm'));
  const parser = new Parser();
  parser.setLanguage(dart);

  const files = [];
  for (const target of targets) walkDirs(target, files);

  let total = 0;
  const byFile = new Map();
  for (const file of files.sort()) {
    const src = fs.readFileSync(file, 'utf8');
    const tree = parser.parse(src);
    const findings = analyzeFile(src, tree, file);
    if (findings.length) {
      byFile.set(file, findings);
      total += findings.length;
    }
  }

  if (total === 0) {
    console.log(`Await-then-use: 0 finding(s) in ${files.length} file(s).`);
    return 0;
  }

  console.log(`Await-then-use: ${total} finding(s) in ${byFile.size} file(s).`);
  console.log('Heuristic: verify each one; a `mounted` guard between the await and the use is safe.\n');
  for (const [file, findings] of byFile) {
    console.log(file);
    for (const f of findings) console.log(`  line ${f.line} [${f.kind}]: ${f.snippet}`);
  }
  return strict ? 1 : 0;
}

main()
  .then((code) => process.exit(code))
  .catch((e) => {
    console.error(e);
    process.exit(1);
  });
