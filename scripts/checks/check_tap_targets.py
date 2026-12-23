#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Report tappable widgets that show an icon and nothing a screen reader reads.

`check_icon_tooltips.py` covers `IconButton`; this covers the hand rolled ones:
a `GestureDetector` / `InkWell` with `onTap` whose subtree draws an `Icon` but
has no `Text`, no `Tooltip` and no `Semantics` label, so assistive technology
announces an unlabeled control.

Heuristic: walk the widget block (balanced parentheses) and look for the
markers above. A block with a `Text` is skipped, because the label comes from
that text.

Usage:  python3 check_tap_targets.py <root> [more roots...]
"""
import os
import re
import sys

OPENERS = ('GestureDetector(', 'InkWell(', 'InkResponse(', 'TextButton(',
           'FilledButton(', 'ElevatedButton(', 'OutlinedButton(',
           'ListTile(', 'IconButton(')
A11Y = re.compile(r'Semantics\(|Tooltip\(|tooltip:|semanticsLabel:|MergeSemantics\(')


def blocks(src):
    """Yield (start, end, head) for every opener call, with balanced parens."""
    for opener in OPENERS:
        for match in re.finditer(re.escape(opener), src):
            depth = 0
            i = match.end() - 1
            while i < len(src):
                char = src[i]
                if char == '(':
                    depth += 1
                elif char == ')':
                    depth -= 1
                    if depth == 0:
                        break
                i += 1
            yield match.start(), i, opener[:-1]


def main() -> int:
    roots = sys.argv[1:] or ['lib']
    files = []
    for root in roots:
        for dirpath, dirnames, filenames in os.walk(root):
            dirnames[:] = [d for d in dirnames if d not in ('.git', 'build')]
            files.extend(os.path.join(dirpath, f) for f in sorted(filenames)
                         if f.endswith('.dart'))
    hits = []
    for path in sorted(files):
        src = open(path, encoding='utf-8', errors='replace').read()
        for start, end, head in blocks(src):
            body = src[start:end]
            if 'onTap:' not in body and 'onPressed:' not in body:
                continue
            if not re.search(r'\bIcon\(', body):
                continue
            # A wrapper such as Semantics(... ) around the control also names it.
            context_before = src[max(0, start - 400):start]
            if re.search(r'\bText\(', body) or A11Y.search(body):
                continue
            tail = context_before[context_before.rfind('Semantics('):] if 'Semantics(' in context_before else ''
            if not tail and 'Tooltip(' in context_before:
                tail = context_before[context_before.rfind('Tooltip('):]
            if re.search(r'label:|message:|semanticsLabel:', tail):
                continue
            if head == 'IconButton':
                continue  # already covered by check_icon_tooltips.py
            line = src[:start].count('\n') + 1
            hits.append('%s:%d  %s with an unlabeled icon' % (path, line, head))
    for hit in hits:
        print(hit)
    print('\n%d tappable icon(s) with no accessible label in %d file(s).'
          % (len(hits), len(files)))
    return 1 if hits else 0


if __name__ == '__main__':
    sys.exit(main())
