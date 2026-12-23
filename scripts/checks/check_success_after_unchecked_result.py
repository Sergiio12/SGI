#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Report success messages shown without looking at what the operation returned.

The provider layer reports failure by returning `Result<T>` and, usually, by
showing its own error message. A screen that awaits the call, throws the result
away and then shows "duplicated" tells the user something that may not have
happened: `duplicateGoal` returns a failure when the goal is not there any more,
and the toast still said "Objetivo duplicado".

Three screens did exactly that. The rule is narrow on purpose:

  * only calls to methods declared as `Future<Result<...>>` count. `bool`
    returns are left alone: `restoreNote` in an undo bar has no place to show an
    error, and flagging all of them produced 96 hits of which three were real;
  * the call has to be a bare statement (or wrapped in `unawaited`), i.e. the
    result is discarded, and the same body must show a success message;
  * `if (result.isSuccess)`, `.then((ok) ...)` and a captured `final result`
    that is inspected are fine.

Usage:  python3 scripts/checks/check_success_after_unchecked_result.py [root ...]
        python3 scripts/checks/check_success_after_unchecked_result.py --selftest
"""
import os
import re
import sys

PROVIDERS = 'lib/providers'

RESULT_METHOD = re.compile(r'^\s*Future<Result<[^>]*>>\s+(\w+)\s*\(', re.M)
SUCCESS = re.compile(r'\bshowSuccessNotification\s*\(|'
                     r'\b_showTopNotification\s*\(|\bshowSnackBar\s*\(')
FUNC = re.compile(r'^  (?:\w[\w<>,\s?]*?)\s+(\w+)\s*\([^;{]*\)\s*'
                  r'(?:async\s*)?\{', re.M)


def brace(src, index):
    depth = 0
    for i in range(index, len(src)):
        if src[i] == '{':
            depth += 1
        elif src[i] == '}':
            depth -= 1
            if depth == 0:
                return src[index + 1:i]
    return src[index + 1:]


def match_paren(src, index):
    depth = 0
    for i in range(index, len(src)):
        if src[i] == '(':
            depth += 1
        elif src[i] == ')':
            depth -= 1
            if depth == 0:
                return i
    return -1


def success_after(body, start):
    """True when a success message appears before the enclosing block closes."""
    depth = 0
    for m in re.finditer(r'[{}]|\bshowSuccessNotification\s*\(|'
                         r'\b_showTopNotification\s*\(|\bshowSnackBar\s*\(',
                         body[start:]):
        token = m.group(0)
        if token == '{':
            depth += 1
        elif token == '}':
            if depth == 0:
                return False
            depth -= 1
        else:
            return True
    return False


def result_methods():
    names = set()
    for name in sorted(os.listdir(PROVIDERS)):
        if not name.endswith('.dart'):
            continue
        with open(os.path.join(PROVIDERS, name), encoding='utf-8') as fh:
            names |= set(RESULT_METHOD.findall(fh.read()))
    return names


def collect(roots):
    files = []
    for root in roots:
        if os.path.isfile(root):
            files.append(root)
            continue
        for dirpath, dirnames, filenames in os.walk(root):
            dirnames[:] = [d for d in dirnames if d not in ('.git', 'build')]
            files.extend(os.path.join(dirpath, f) for f in sorted(filenames)
                         if f.endswith('.dart'))
    return sorted(files)


def analyse(src, methods):
    """[(line, method)] for a discarded Result that leads to a success message."""
    problems = []
    for m in FUNC.finditer(src):
        body = brace(src, m.end() - 1)
        if not SUCCESS.search(body):
            continue
        for call in re.finditer(r'\b(%s)\s*\(' % '|'.join(sorted(methods)), body):
            # Everything between the start of the statement and the call: an
            # assignment, a `return` or an `if` means the value is looked at.
            statement_start = max(body.rfind(ch, 0, call.start())
                                  for ch in ';{}') + 1
            prefix = body[statement_start:call.start()]
            if re.search(r'(?<![=!<>])=(?!=)', prefix):
                continue
            if re.search(r'\b(?:return|if|switch|assert)\b', prefix):
                continue
            # Skip the argument list to the end of the statement.
            close = match_paren(body, call.end() - 1)
            if close == -1:
                continue
            tail = body[close + 1:]
            statement_end = tail.find(';')
            if statement_end == -1:
                continue
            if re.match(r'\s*\.then\(', tail):
                continue
            # The message has to come after the call, inside the same block: a
            # success shown in a sibling branch is a different code path (the
            # template branch of _save() shows one, the plain branch does not).
            if not success_after(body, close + 1 + statement_end):
                continue
            line = src.count('\n', 0, m.start()) + 1
            problems.append((line, call.group(1)))
    return problems


SELFTEST_PROVIDERS = {
    'lib/providers/demo_provider.dart': '''
class DemoProvider {
  Future<Result<Thing>> duplicateThing(String id) async {
    return Result.success(Thing());
  }
  Future<bool> restoreThing(String id) async => true;
}
''',
}

SELFTEST_BAD = '''
class Screen extends StatefulWidget {
  Future<void> _duplicate(BuildContext context) async {
    final provider = context.read<DemoProvider>();
    await provider.duplicateThing('x');
    if (mounted) showSuccessNotification('duplicado');
  }
}
'''

SELFTEST_GOOD_CHECKED = SELFTEST_BAD.replace(
    "await provider.duplicateThing('x');",
    "final result = await provider.duplicateThing('x');").replace(
    "if (mounted) showSuccessNotification('duplicado');",
    "if (result.isSuccess && mounted) showSuccessNotification('duplicado');")

SELFTEST_GOOD_BOOL = '''
class Screen {
  void _undo(BuildContext context) {
    final provider = context.read<DemoProvider>();
    provider.restoreThing('x');
    showSuccessNotification('restaurado');
  }
}
'''


def selftest():
    import tempfile
    global PROVIDERS
    failures = 0
    with tempfile.TemporaryDirectory() as tmp:
        for name, body in SELFTEST_PROVIDERS.items():
            path = os.path.join(tmp, name)
            os.makedirs(os.path.dirname(path), exist_ok=True)
            with open(path, 'w', encoding='utf-8') as fh:
                fh.write(body)
        saved, PROVIDERS = PROVIDERS, os.path.join(tmp, 'lib/providers')
        try:
            methods = result_methods()
        finally:
            PROVIDERS = saved
        cases = [
            ('discarded Result then success', SELFTEST_BAD, 1),
            ('checked before the message', SELFTEST_GOOD_CHECKED, 0),
            ('a bool return is not this bug', SELFTEST_GOOD_BOOL, 0),
        ]
        for name, src, expected in cases:
            found = len(analyse(src, methods))
            ok = found == expected
            if not ok:
                failures += 1
            print(f"  {'ok ' if ok else 'FAIL'} {name}: {found}, "
                  f"expected {expected}")
    print(f'selftest: {len(cases) - failures}/{len(cases)} ok')
    return 1 if failures else 0


def main():
    if '--selftest' in sys.argv[1:]:
        return selftest()
    roots = [a for a in sys.argv[1:] if not a.startswith('-')] or \
        ['lib/screen', 'lib/widgets']
    methods = result_methods()
    problems = []
    for path in collect(roots):
        with open(path, encoding='utf-8') as fh:
            src = fh.read()
        for line, method in analyse(src, methods):
            problems.append(f'{path}:{line}: `{method}()` result thrown away, '
                            f'then a success message')
    for problem in problems:
        print(problem)
    print(f'{len(problems)} success message(s) after an unchecked Result.')
    return 1 if problems else 0


if __name__ == '__main__':
    sys.exit(main())
