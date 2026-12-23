#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Report controllers, focus nodes and lifecycle observers that outlive.

Controllers created inside a dialog or sheet helper outlive their route when
nothing calls `dispose()`, and a `FocusNode` built inside a `builder` is
recreated on every rebuild (the field loses focus and the old node leaks).

Heuristic: for every `X controller = X(` in a file, look for a `controller
.dispose` somewhere after the creation. Disposal through a helper that takes
the object as an argument is not detected, so review a hit before changing
anything.

`StreamSubscription` fields get the same treatment as a controller: a
subscription that is never cancelled keeps its callback (and everything the
callback captures) alive, and the stream keeps calling it after the screen is
gone. The diary editor leaked one per opened entry until this check existed.

A controller created *inside* `build()` (or a `_build*` helper it calls) is the
same leak from the other side: a new instance on every frame, and only the last
one is in a field to be disposed. The rule only looks at method bodies, so the
normal `final _c = TextEditingController();` field declaration never matches.

The second half is the same idea for `WidgetsBinding.instance.addObserver(x)`:
an observer that is never removed keeps receiving lifecycle events after its
widget (or its test) is gone. `addObserver(this)` needs `removeObserver(this)`
in the same file, and a named object needs its own remove. The one exception
is an observer that is meant to live as long as the process, and it is listed
in ALLOW with the reason.

Usage:  python3 scripts/checks/check_controllers.py <root> [more roots...]
        python3 scripts/checks/check_controllers.py --selftest
"""
import os
import re
import sys
import tempfile

KINDS = ('TextEditingController', 'FocusNode', 'ScrollController',
         'PageController', 'TabController', 'AnimationController')

OBSERVER_ADD = 'WidgetsBinding.instance.addObserver('
OBSERVER_REMOVE = 'WidgetsBinding.instance.removeObserver('


def observer_arguments_in(src, call):
    """Arguments of every `call` occurrence, with balanced parentheses.

    A regex cannot do this one: the argument may be a constructor call
    (`_ErrorLogFlushObserver()`), whose own parentheses close before the
    call's.
    """
    arguments = []
    start = 0
    while True:
        index = src.find(call, start)
        if index == -1:
            return arguments
        i = index + len(call)
        depth = 1
        while i < len(src) and depth:
            if src[i] == '(':
                depth += 1
            elif src[i] == ')':
                depth -= 1
            i += 1
        arguments.append(src[index + len(call):i - 1].strip())
        start = i

# An observer installed in `main()` before the app is built lives exactly as
# long as the process; there is no widget to remove it from.
ALLOW = {
    ('lib/main.dart', '_ErrorLogFlushObserver()'):
        'installed once in main(), lives as long as the process',
    ('lib/main.dart', 'const BackButtonFocusGuard()'):
        'installed once in main(), lives as long as the process',
}


SUBSCRIPTION = re.compile(
    r'StreamSubscription\s*<[^>]*>\s*\??\s*([A-Za-z_]\w*)\s*;')

# A `.listen(` whose statement does not bind the result: the handle is lost,
# so nothing can cancel it.
LISTEN = re.compile(r'\.listen\s*\(')
STATEMENT_START = re.compile(r'[;{}]')
ASSIGNMENT = re.compile(r'(?<![=!<>])=(?!=|>)')


def subscription_hits(path, src):
    hits = []
    for match in SUBSCRIPTION.finditer(src):
        name = match.group(1)
        if re.search(r'\b%s\s*\?\.\s*cancel\s*\(' % re.escape(name), src):
            continue
        if re.search(r'\b%s\.cancel\s*\(' % re.escape(name), src):
            continue
        line = src[:match.start()].count('\n') + 1
        hits.append('%s:%d  subscription %s is never cancelled'
                    % (path, line, name))
    for match in LISTEN.finditer(src):
        start = max(0, match.start() - 400)
        boundary = 0
        for statement in STATEMENT_START.finditer(src, start, match.start()):
            boundary = statement.end()
        if ASSIGNMENT.search(src, boundary, match.start()):
            continue
        line = src[:match.start()].count('\n') + 1
        hits.append('%s:%d  listen() result discarded, cannot be cancelled'
                    % (path, line))
    return hits


def observer_hits(path, src):
    hits = []
    for match in re.finditer(re.escape(OBSERVER_ADD), src):
        arguments = observer_arguments_in(src[match.start():], OBSERVER_ADD)
        argument = arguments[0]
        if (path.replace(os.sep, '/'), argument) in ALLOW:
            continue
        removed = observer_arguments_in(src, OBSERVER_REMOVE)
        if argument not in removed:
            line = src[:match.start()].count('\n') + 1
            hits.append('%s:%d  observer %s is never removed'
                        % (path, line, argument))
    return hits


BUILD_METHOD = re.compile(
    r'(?:Widget|void|List<Widget>|Future<void>)\s+(_?build\w*)\s*\([^)]*\)'
    r'\s*(?:async\s*)?\{')
CREATION_IN_BODY = re.compile(
    r'\b(\w+)\s*=\s*(%s)\s*\(' % '|'.join(KINDS))


def creation_in_build_hits(path, src):
    hits = []
    for method in BUILD_METHOD.finditer(src):
        i = method.end()
        depth = 1
        while i < len(src) and depth:
            if src[i] == '{':
                depth += 1
            elif src[i] == '}':
                depth -= 1
            i += 1
        body = src[method.end():i - 1]
        for match in CREATION_IN_BODY.finditer(body):
            line = src[:method.end()].count('\n') + 1 + body[:match.start()].count('\n')
            hits.append('%s:%d  %s %s is created inside %s()'
                        % (path, line, match.group(2), match.group(1),
                           method.group(1)))
    return hits


def collect_files(roots):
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


def scan(files):
    hits = []
    observer_findings = []
    subscription_findings = []
    build_findings = []
    for path in files:
        src = open(path, encoding='utf-8', errors='replace').read()
        for match in re.finditer('(%s)\\s*\\(' % '|'.join(KINDS), src):
            line_start = src.rfind('\n', 0, match.start()) + 1
            line = src[line_start:src.find('\n', match.start())]
            name = re.search(r'([A-Za-z_]\w*)\s*=\s*%s\s*\(' % match.group(1), line)
            if not name:
                continue
            if re.search(r'\b%s\.dispose\b' % re.escape(name.group(1)),
                         src[match.end():]):
                continue
            hits.append('%s:%d  %s %s'
                        % (path, src[:match.start()].count('\n') + 1,
                           match.group(1), name.group(1)))
        observer_findings.extend(observer_hits(path, src))
        subscription_findings.extend(subscription_hits(path, src))
        build_findings.extend(creation_in_build_hits(path, src))
    # A controller created in build is reported once, by the sharper rule: the
    # generic one would also flag it and the two lines say the same thing.
    in_build = {finding.split('  ')[0] for finding in build_findings}
    hits = [hit for hit in hits if hit.split('  ')[0] not in in_build]
    return hits, observer_findings, subscription_findings, build_findings


SELFTEST_FILES = {
    'good.dart': '''
class Good extends State<X> {
  final TextEditingController _c = TextEditingController();
  StreamSubscription<void>? _sub;
  void initState() {
    WidgetsBinding.instance.addObserver(this);
    _sub = stream.listen((_) {});
  }
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sub?.cancel();
    _c.dispose();
    super.dispose();
  }
}
''',
    'bad_controller.dart': '''
class Bad extends State<X> {
  final TextEditingController _c = TextEditingController();
}
''',
    'bad_observer.dart': '''
class Bad extends State<X> {
  void initState() { WidgetsBinding.instance.addObserver(this); }
}
''',
    'bad_subscription.dart': '''
class Bad extends State<X> {
  StreamSubscription<void>? _sub;
  void initState() { _sub = stream.listen((_) {}); }
}
''',
    'bad_listen.dart': '''
class Bad extends State<X> {
  void initState() { changes.listen((_) {}); }
}
''',
    'bad_build_controller.dart': '''
class Bad extends State<X> {
  Widget build(BuildContext context) {
    final c = TextEditingController();
    return TextField(controller: c);
  }
}
''',
}


def selftest() -> int:
    with tempfile.TemporaryDirectory() as tmp:
        for name, body in SELFTEST_FILES.items():
            with open(os.path.join(tmp, name), 'w', encoding='utf-8') as handle:
                handle.write(body)
        hits, observers, subscriptions, in_build = scan(collect_files([tmp]))

    expected = (1, 1, 2, 1)
    got = (len(hits), len(observers), len(subscriptions), len(in_build))
    if got != expected:
        print('selftest FAILED: controllers/observers/subscriptions/in-build %s, '
              'expected %s' % (got, expected))
        for line in hits + observers + subscriptions + in_build:
            print('  ' + line)
        return 1
    print('selftest OK (1 undisposed controller, 1 observer, 2 subscriptions, '
          '1 controller created in build; the guarded file is clean)')
    return 0


def main() -> int:
    if sys.argv[1:] == ['--selftest']:
        return selftest()
    roots = sys.argv[1:] or ['lib']
    files = collect_files(roots)

    hits, observer_findings, subscription_findings, build_findings = scan(files)

    for hit in hits:
        print(hit)
    for hit in observer_findings:
        print(hit)
    for hit in subscription_findings:
        print(hit)
    for hit in build_findings:
        print(hit)
    print('\n%d undisposed controller(s)/focus node(s), %d lifecycle '
          'observer(s) never removed, %d subscription(s) never cancelled and '
          '%d controller(s) created inside build, in %d file(s).'
          % (len(hits), len(observer_findings), len(subscription_findings),
             len(build_findings), len(files)))
    return 1 if (hits or observer_findings or subscription_findings
                 or build_findings) else 0


if __name__ == '__main__':
    sys.exit(main())
