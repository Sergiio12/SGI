#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Report `TabController(length:)` values that disagree with the tabs on screen.

`TabController` asserts in debug builds when its `length` is smaller than the
number of `Tab` widgets in `TabBar.tabs` or the number of children in
`TabBarView`. In release the assert is gone, so a mismatch is worse: the pages
still build, but the indicator and the swipe positions refer to a different
list than the one being painted. Either way nothing in `flutter analyze` can
see it — both numbers are ordinary integers — and a test that only pumps the
screen does not necessarily reach the assert.

The checker reads the three literals the framework compares at runtime:

  * `TabController(length: N, ...)`
  * `TabBar(tabs: [ ... ])` — counts the top-level `Tab` widgets
  * `TabBarView(children: [ ... ])` — counts the top-level children

and reports a file when `N` differs from either list. Parens, brackets and
braces are matched with a small Dart lexer that ignores comments and strings,
so a comma inside `Tab(text: 'a, b')` or inside `padding: EdgeInsets.all(4)`
does not split an entry. A list built with a spread (`...tabs`) or a
collection-`for` cannot be counted statically; those files are reported as
unmeasurable instead of being guessed.

Usage:  python3 scripts/checks/check_tab_counts.py [root ...]
        python3 scripts/checks/check_tab_counts.py --selftest
"""
import os
import re
import sys

CONTROLLER = re.compile(r'\bTabController\s*\(')
TAB_BAR = re.compile(r'\bTabBar\s*\(')
TAB_VIEW = re.compile(r'\bTabBarView\s*\(')
LENGTH = re.compile(r'\blength\s*:\s*(\d+)')
TABS = re.compile(r'\btabs\s*:\s*(?:const\s+)?\[')
CHILDREN = re.compile(r'\bchildren\s*:\s*(?:const\s+)?\[')
TOP_TAB = re.compile(r'^\s*(?:const\s+)?Tab\s*\(', re.S)
# A spread or a collection-if/for only makes the list uncountable when it
# sits at the top level of the list, i.e. at the start of an item.
UNCOUNTABLE = re.compile(r'^\s*(?:\.\.\.|(?:for|if)\s*\()', re.S)

PAIRS = {'(': ')', '[': ']', '{': '}'}
CLOSERS = {')': '(', ']': '[', '}': '{'}


def mask(src):
    """Blank out comments and string contents, keeping every offset."""
    out = list(src)
    i, n = 0, len(src)
    while i < n:
        c = src[i]
        if c == '/' and i + 1 < n and src[i + 1] == '/':
            while i < n and src[i] != '\n':
                out[i] = ' '
                i += 1
            continue
        if c == '/' and i + 1 < n and src[i + 1] == '*':
            depth = 1
            out[i] = out[i + 1] = ' '
            i += 2
            while i < n and depth:
                if src.startswith('/*', i):
                    depth += 1
                    out[i] = out[i + 1] = ' '
                    i += 2
                elif src.startswith('*/', i):
                    depth -= 1
                    out[i] = out[i + 1] = ' '
                    i += 2
                else:
                    if src[i] != '\n':
                        out[i] = ' '
                    i += 1
            continue
        if c == 'r' and i + 1 < n and src[i + 1] in '"\'':
            i += 1  # raw marker; the quote is handled below, escapes off
            raw = True
        else:
            raw = False
        if c in '"\'':
            quote = src[i:i + 3] if src[i:i + 3] in ("'''", '"""') else c
            out[i:i + len(quote)] = ' ' * len(quote)
            i += len(quote)
            while i < n and not src.startswith(quote, i):
                if not raw and src[i] == '\\' and i + 1 < n:
                    out[i] = ' '
                    if src[i + 1] != '\n':
                        out[i + 1] = ' '
                    i += 2
                    continue
                if src[i] != '\n':
                    out[i] = ' '
                i += 1
            out[i:i + len(quote)] = ' ' * len(quote)
            i += len(quote)
            continue
        i += 1
    return ''.join(out)


def balanced(masked, open_idx):
    """Return the text between the bracket at `open_idx` and its match."""
    opening = masked[open_idx]
    depth = 0
    for i in range(open_idx, len(masked)):
        c = masked[i]
        if c in PAIRS:
            depth += 1
        elif c in CLOSERS:
            depth -= 1
            if depth == 0:
                return masked[open_idx + 1:i], i
    return masked[open_idx + 1:], len(masked)


def top_level_items(body):
    """Split a list body on commas at depth zero. None if uncountable."""
    items, depth, start = [], 0, 0
    for i, c in enumerate(body):
        if c in PAIRS:
            depth += 1
        elif c in CLOSERS:
            depth -= 1
        elif c == ',' and depth == 0:
            items.append(body[start:i])
            start = i + 1
    items.append(body[start:])
    items = [it for it in items if it.strip()]
    if any(UNCOUNTABLE.search(it) for it in items):
        return None
    return items


def inspect(src):
    """Return (length, tabs, views, problems) for one Dart source."""
    masked = mask(src)
    # Only a `length:` inside TabController(...) parens counts.
    lengths = []
    for ctl in CONTROLLER.finditer(masked):
        body, _ = balanced(masked, ctl.end() - 1)
        m = LENGTH.search(body)
        if m:
            lengths.append(int(m.group(1)))
    lengths = list(dict.fromkeys(lengths))

    problems = []
    if not lengths:
        return None, None, None, problems
    if len(lengths) > 1:
        # More than one controller per file: nothing to compare against.
        return None, None, None, problems
    length = lengths[0]

    def counted(pattern, field, counter):
        out = []
        for m in pattern.finditer(masked):
            body, _ = balanced(masked, m.end() - 1)
            f = re.search(field, body)
            if not f:
                continue
            items, _ = balanced(body, f.end() - 1)
            top = top_level_items(items)
            out.append(None if top is None else sum(1 for it in top if counter(it)))
        return out

    tabs = counted(TAB_BAR, TABS, lambda it: bool(TOP_TAB.match(it)))
    views = counted(TAB_VIEW, CHILDREN, lambda it: True)

    for m in TAB_BAR.finditer(masked):
        body, _ = balanced(masked, m.end() - 1)
        if 'tabs:' not in body:
            problems.append('a TabBar with no `tabs:` list')
    if not tabs:
        problems.append('TabController with no TabBar in this file')
    if not views:
        problems.append('TabController with no TabBarView in this file')
    for count in tabs:
        if count is None:
            problems.append('TabBar.tabs is built at runtime (spread or for)')
        elif count != length:
            problems.append(f'TabController(length: {length}) '
                            f'but TabBar has {count} Tab')
    for count in views:
        if count is None:
            problems.append('TabBarView.children is built at runtime')
        elif count != length:
            problems.append(f'TabController(length: {length}) '
                            f'but TabBarView has {count} child')
    return length, tabs, views, problems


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


SELFTEST_GOOD = '''
class _Ok extends StatefulWidget { @override State<_Ok> createState() => _OkState(); }
class _OkState extends State<_Ok> with SingleTickerProviderStateMixin {
  late final TabController _t = TabController(length: 2, vsync: this);
  @override
  Widget build(BuildContext context) => Column(children: [
    TabBar(controller: _t, tabs: [
      Tab(text: 'uno, con coma'),
      Tab(child: Row(children: [Icon(Icons.a), SizedBox(width: 6)])),
    ]),
    Expanded(child: TabBarView(controller: _t, children: [
      const _A(),
      const _B(),
    ])),
  ]);
}
'''

# length 3, two tabs and three views
SELFTEST_BAD_TABS = SELFTEST_GOOD.replace('length: 2', 'length: 3')

# length 2, two tabs and three views
SELFTEST_BAD_VIEWS = SELFTEST_GOOD.replace(
    '      const _B(),\n    ])),',
    '      const _B(),\n      const _C(),\n    ])),')

# A TabBar that lives in a delegate class, as project_detail_screen does.
SELFTEST_DELEGATE = '''
class _Delegate {
  Widget build(BuildContext context) => TabBar(
    controller: _c,
    tabs: const [Tab(text: 'a'), Tab(text: 'b'), Tab(text: 'c')],
  );
}
class _Screen {
  late final TabController _c = TabController(length: 3, vsync: this);
  Widget build(BuildContext context) => TabBarView(
    controller: _c,
    children: const [_A(), _B(), _C()],
  );
}
'''


def selftest():
    cases = [
        ('good', SELFTEST_GOOD, 0),
        ('bad tabs and views', SELFTEST_BAD_TABS, 2),
        ('bad views', SELFTEST_BAD_VIEWS, 1),
        ('delegate', SELFTEST_DELEGATE, 0),
    ]
    failures = 0
    for name, src, expected in cases:
        _, _, _, problems = inspect(src)
        ok = len(problems) == expected
        if not ok:
            failures += 1
        print(f"  {'ok ' if ok else 'FAIL'} {name}: "
              f"{len(problems)} problem(s), expected {expected}"
              + ('' if ok else f' -> {problems}'))
    good_masked = mask(SELFTEST_GOOD)
    if 'uno, con coma' in good_masked:
        print('  FAIL the lexer did not blank a string literal')
        failures += 1
    if len(mask(SELFTEST_GOOD)) != len(SELFTEST_GOOD):
        print('  FAIL masking changed the length, offsets would drift')
        failures += 1
    print(f"selftest: {len(cases) + 2 - failures}/{len(cases) + 2} ok")
    return 1 if failures else 0


def main():
    args = [a for a in sys.argv[1:] if not a.startswith('-')]
    if '--selftest' in sys.argv[1:]:
        return selftest()
    roots = args or ['lib']
    files = collect_files(roots)
    total = 0
    screens = 0
    for path in files:
        with open(path, encoding='utf-8') as fh:
            src = fh.read()
        length, tabs, views, problems = inspect(src)
        if length is None:
            continue
        screens += 1
        for problem in problems:
            total += 1
            print(f'{path}: {problem}')
    print(f'{screens} tab screen(s) checked, {total} problem(s).')
    return 1 if total else 0


if __name__ == '__main__':
    sys.exit(main())
