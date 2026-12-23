#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Report tests that cannot fail.

A `test('appearance settings', () async {});` is reported green forever and
counts as coverage in every summary, and a `testWidgets('shows project count')`
that pumps the widget and asserts nothing proves only that the widget builds.
Both existed here. The suite had 2 such cases and 0 of them were intentional.

Rules:

  * a test body with no statements at all is always a finding;
  * a test with no `expect`/`expectLater`/`fail`/`throwsA` is a finding unless
    it calls a function declared in the same file that does assert, directly
    or through another such function.

The second rule is deliberately quiet about helpers: `withAppTour(tester, ...)`
asserts at the end of its own body, and a test that delegates to it is not
"assertion free". Helpers declared in another file cannot be followed, so they
need an entry in ALLOW with the reason.

Usage:  python3 scripts/checks/check_test_assertions.py [root ...]
        python3 scripts/checks/check_test_assertions.py --selftest
"""
import os
import re
import sys
import tempfile

TEST_CASE = re.compile(r'\b(?:test|testWidgets)\s*\(\s*([\'"])(.+?)\1\s*,', re.S)
ASSERTION = re.compile(r'\bexpect(?:Later)?\s*\(|\bfail\s*\(|throwsA')
FUNCTION = re.compile(
    r'(?:Future<[^>]*>|Future|void|bool|String|int|double|Widget)\s+'
    r'(\w+)\s*\([^;{]*\)\s*(?:async\s*)?\{')

# Tests that assert through a helper in another file: (basename, test name).
ALLOW = {}


def collect_files(roots):
    files = []
    for root in roots:
        if os.path.isfile(root):
            files.append(root)
            continue
        for dirpath, dirnames, filenames in os.walk(root):
            dirnames[:] = [d for d in dirnames if d not in ('.git', 'build')]
            files.extend(os.path.join(dirpath, f) for f in sorted(filenames)
                         if f.endswith('_test.dart'))
    return sorted(files)


def body_brace(src, start):
    """Index of the first `{` after `start` that is code, not a string.

    `test('${a}: ${b}', () { ... })` used to hand the `{` of `${...}` to
    `block_at`, so the "body" was a fragment of the test name and a test with
    real assertions was reported as asserting nothing. Two of them appeared
    the first time a test name interpolated a value.
    """
    i, n = start, len(src)
    while i < n:
        c = src[i]
        if c == '/' and i + 1 < n and src[i + 1] == '/':
            while i < n and src[i] != '\n':
                i += 1
            continue
        if c == '/' and i + 1 < n and src[i + 1] == '*':
            end = src.find('*/', i + 2)
            i = n if end == -1 else end + 2
            continue
        if c == 'r' and i + 1 < n and src[i + 1] in '"\'':
            i += 1
            continue
        if c in '"\'':
            quote = src[i:i + 3] if src[i:i + 3] in ("'''", '"""') else c
            i += len(quote)
            while i < n and not src.startswith(quote, i):
                if src[i] == '\\':
                    i += 2
                    continue
                i += 1
            i += len(quote)
            continue
        if c == '{':
            return i
        i += 1
    return -1


def block_at(src, brace):
    """Text between `brace` and its matching close brace (exclusive)."""
    depth = 0
    i = brace
    while i < len(src):
        if src[i] == '{':
            depth += 1
        elif src[i] == '}':
            depth -= 1
            if depth == 0:
                return src[brace + 1:i]
        i += 1
    return src[brace + 1:]


def functions(src):
    return {m.group(1): block_at(src, m.end() - 1)
            for m in FUNCTION.finditer(src)}


def asserting_functions(src):
    bodies = functions(src)
    asserting = {name for name, body in bodies.items() if ASSERTION.search(body)}
    changed = True
    while changed:
        changed = False
        for name, body in bodies.items():
            if name in asserting:
                continue
            if any(re.search(r'\b%s\s*\(' % other, body) for other in asserting):
                asserting.add(name)
                changed = True
    return asserting


def scan(files):
    findings = []
    for path in files:
        src = open(path, encoding='utf-8', errors='replace').read()
        asserting = asserting_functions(src)
        for match in TEST_CASE.finditer(src):
            open_paren = src.find('(', match.start())
            if open_paren == -1:
                continue
            brace = body_brace(src, open_paren)
            if brace == -1:
                continue
            body = block_at(src, brace)
            name = match.group(2)
            line = src[:match.start()].count('\n') + 1
            if not body.strip():
                findings.append('%s:%d  %r has an empty body and can never fail'
                                % (path, line, name))
                continue
            if ASSERTION.search(body):
                continue
            if any(re.search(r'\b%s\s*\(' % helper, body) for helper in asserting):
                continue
            if (os.path.basename(path), name) in ALLOW:
                continue
            findings.append('%s:%d  %r asserts nothing' % (path, line, name))
    return findings


SELFTEST_FILES = {
    'good_test.dart': '''
void checkAll(String lang) {
  expect(lang, isNotEmpty);
}

void main() {
  test('inline', () {
    expect(1 + 1, 2);
  });
  test('through a local helper', () {
    checkAll('es');
  });
  testWidgets('pumps and checks', (tester) async {
    await tester.pumpWidget(Container());
    expect(find.byType(Container), findsOneWidget);
  });
  test('interpolated name \${a}: \${b}', () {
    expect(a, b);
  });
  test('a name with a brace { in it', () {
    expect(1, 1);
  });
}
''',
    'bad_empty_test.dart': '''
void main() {
  test('placeholder', () async {
  });
}
''',
    'bad_no_assertion_test.dart': '''
void main() {
  testWidgets('pumps only', (tester) async {
    await tester.pumpWidget(Container());
    await tester.pumpAndSettle();
  });
}
''',
}


def selftest() -> int:
    with tempfile.TemporaryDirectory() as tmp:
        for name, body in SELFTEST_FILES.items():
            with open(os.path.join(tmp, name), 'w', encoding='utf-8') as handle:
                handle.write(body)
        findings = scan(collect_files([tmp]))

    if len(findings) != 2:
        print('selftest FAILED: %d finding(s), expected 2' % len(findings))
        for line in findings:
            print('  ' + line)
        return 1
    for expected in ('placeholder', 'pumps only'):
        if not any(expected in line for line in findings):
            print('selftest FAILED: %r was not reported' % expected)
            for line in findings:
                print('  ' + line)
            return 1
    quiet = ('inline', 'local helper', 'pumps and checks', 'interpolated name',
             'a name with a brace')
    for name in quiet:
        if any(name in line for line in findings):
            print('selftest FAILED: %r has assertions but was reported' % name)
            for line in findings:
                print('  ' + line)
            return 1
    print('selftest OK (1 empty test and 1 assertion-free test reported; the '
          'five that assert are clean, including one whose name interpolates '
          'and one whose name contains a brace)')
    return 0


def main() -> int:
    if sys.argv[1:] == ['--selftest']:
        return selftest()
    roots = sys.argv[1:] or ['test']
    files = collect_files(roots)
    findings = scan(files)
    for line in findings:
        print(line)
    print('\n%d test(s) that cannot fail, in %d file(s).'
          % (len(findings), len(files)))
    return 1 if findings else 0


if __name__ == '__main__':
    sys.exit(main())
