#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Report icon-only buttons that screen readers cannot announce.

An `IconButton` without `tooltip` has no label: VoiceOver and TalkBack read
"button" and nothing else. The tooltip also powers the desktop hover hint
and the long-press hint on mobile.

Usage:  python3 scripts/checks/check_icon_tooltips.py <root> [more roots...]
"""
import os
import re
import sys


def blocks(src, opener):
    """Yield (start, end) spans of every `opener` regex match with balanced parens."""
    for match in re.finditer(opener, src):
        depth = 0
        k = match.end() - 1
        while k < len(src):
            if src[k] == '(':
                depth += 1
            elif src[k] == ')':
                depth -= 1
                if depth == 0:
                    break
            k += 1
        yield match.start(), match.end(), k


def main() -> int:
    roots = sys.argv[1:] or ['lib']
    files = []
    for root in roots:
        if os.path.isfile(root):
            files.append(root)
            continue
        for dirpath, dirnames, filenames in os.walk(root):
            dirnames[:] = [d for d in dirnames if d not in ('.git', 'build', 'l10n')]
            files.extend(os.path.join(dirpath, f) for f in sorted(filenames)
                         if f.endswith('.dart'))

    hits = []
    for path in sorted(files):
        src = open(path, encoding='utf-8', errors='replace').read()
        # `(?<![\w])` keeps `_HeaderIconButton(` from matching: the class name
        # contains `IconButton(` as a substring and it already wraps Semantics.
        semantics = [
            (start, close)
            for start, _end, close in blocks(src, r'(?<![\w])Semantics\(')
            if 'label:' in src[start:close]
        ]
        for start, _end, close in blocks(src, r'(?<![\w])IconButton\('):
            body = src[start:close]
            if 'tooltip:' in body or 'Semantics(' in body:
                continue
            if any(s < start < c for s, c in semantics):
                continue
            hits.append('%s:%d' % (path, src[:start].count('\n') + 1))

    for hit in hits:
        print(hit)
    print('\n%d icon button(s) without tooltip in %d file(s).'
          % (len(hits), len(files)))
    return 1 if hits else 0


if __name__ == '__main__':
    sys.exit(main())
