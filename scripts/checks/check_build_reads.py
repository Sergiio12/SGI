#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Report providers read (not watched) while a widget is being built.

`context.read<T>()` returns the value without subscribing, which is exactly
what a callback wants and exactly what a build method must not do when the
value reaches the screen: the widget is built once and never rebuilt for that
provider's changes.

It happened twice in this tree, both invisible in a screenshot and in a test
that only pumps once:

  * `NoteCard` painted tag names with `read`. The notes list lives inside the
    home `IndexedStack` and nothing above the card watches `TagsProvider`, so
    renaming a tag left every note showing the old name.
  * The same card in the notes grid, and the note editor's metadata row, had
    the same shape.

Only calls at the top level of a `build()`/`_build*()` body are reported: a
`read` inside a closure (an `onPressed`, a `builder`) is the correct use and
the checker must not train people to ignore it.

A `read` in build is legitimate when the value changes only through something
that already rebuilds the widget (a parent `watch` or a `Consumer` above the
call). Those are listed in ALLOW with the reason, keyed by file and provider.

Usage:  python3 scripts/checks/check_build_reads.py [root ...]
        python3 scripts/checks/check_build_reads.py --selftest
"""
import os
import re
import sys
import tempfile

BUILD_METHOD = re.compile(r'\b(?:\w+(?:<[^>]*>)?\s+)?(_?build\w*)\s*\([^)]*\)\s*\{')
READ = re.compile(r'\bcontext\.read<\s*(\w+)\s*>\s*\(')

ALLOW = {
    ('lib/screen/notes/notes_screen.dart', 'NotesProvider'):
        'build() watches NotesProvider, so this helper is rebuilt with it',
    ('lib/screen/search/search_screen.dart', 'SearchProvider'):
        'called from inside Consumer<SearchProvider>, which is the dependency',
}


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


def block_at(src, brace):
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


def depths(body, index):
    """Brace, parenthesis and bracket depth before `index`."""
    braces = body.count('{', 0, index) - body.count('}', 0, index)
    parens = body.count('(', 0, index) - body.count(')', 0, index)
    brackets = body.count('[', 0, index) - body.count(']', 0, index)
    return braces, parens, brackets


def scan(files):
    findings = []
    for path in files:
        src = open(path, encoding='utf-8', errors='replace').read()
        for method in BUILD_METHOD.finditer(src):
            name = method.group(1)
            if name != 'build' and not name.startswith('_build'):
                continue
            body = block_at(src, method.end() - 1)
            for match in READ.finditer(body):
                if any(depths(body, match.start())):
                    continue
                provider = match.group(1)
                key = (path.replace('\\', '/'), provider)
                if key in ALLOW:
                    continue
                line = src[:method.end()].count('\n') + 1 + \
                    body[:match.start()].count('\n')
                findings.append(
                    "%s:%d  read<%s>() while building %s(); the widget will "
                    "not rebuild when it changes" % (path, line, provider, name))
    return findings


SELFTEST_FILES = {
    'good.dart': '''
class Good extends StatelessWidget {
  Widget build(BuildContext context) {
    final a = context.watch<A>();
    return Button(onPressed: () => context.read<B>().save(), child: Text('x'));
  }
}
''',
    'bad.dart': '''
class Bad extends StatelessWidget {
  Widget build(BuildContext context) {
    final tags = context.read<Tags>();
    return Text(tags.first.name);
  }
}
''',
    'bad_helper.dart': '''
class Bad extends State<X> {
  Widget _buildRow() {
    final n = context.read<Notes>();
    return Text('$n');
  }
}
''',
}


def selftest() -> int:
    with tempfile.TemporaryDirectory() as tmp:
        for name, body in SELFTEST_FILES.items():
            with open(os.path.join(tmp, name), 'w', encoding='utf-8') as handle:
                handle.write(body)
        findings = scan(collect_files([tmp]))

    expected = 2
    if len(findings) != expected:
        print('selftest FAILED: %d finding(s), expected %d'
              % (len(findings), expected))
        for line in findings:
            print('  ' + line)
        return 1
    if any('good.dart' in line for line in findings):
        print('selftest FAILED: the file using watch() and a callback read was '
              'reported')
        return 1
    print('selftest OK (a top-level read in build and in a _build helper are '
          'reported; watch() and a read inside a callback are clean)')
    return 0


def main() -> int:
    if sys.argv[1:] == ['--selftest']:
        return selftest()
    roots = sys.argv[1:] or ['lib']
    files = collect_files(roots)
    findings = scan(files)
    for line in findings:
        print(line)
    print('\n%d provider(s) read while building, in %d file(s).'
          % (len(findings), len(files)))
    return 1 if findings else 0


if __name__ == '__main__':
    sys.exit(main())
