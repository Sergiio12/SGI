#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Report files with mixed line endings.

Bulk edits that append `\\r\\n` to an LF file (or the reverse) leave a few stray
lines behind. The diff then shows whole blocks as changed, or a later editor
"fixes" the file and hides the real modification. Every file should use a
single convention: LF everywhere except the ones already stored with CRLF.

Usage:  python3 check_line_endings.py [root ...]
"""
import os
import sys

SKIP_DIRS = {'.git', 'build', '.dart_tool', 'node_modules'}


def main() -> int:
    roots = sys.argv[1:] or ['lib', 'test', 'scripts']
    problems = []
    checked = 0
    for root in roots:
        if os.path.isfile(root):
            files = [root]
        else:
            files = []
            for dirpath, dirnames, filenames in os.walk(root):
                dirnames[:] = [d for d in dirnames if d not in SKIP_DIRS]
                files.extend(os.path.join(dirpath, f) for f in sorted(filenames))
        for path in files:
            if not path.endswith(('.dart', '.py', '.sh', '.js', '.yaml', '.md', '.json')):
                continue
            if path.endswith('package-lock.json'):
                continue
            data = open(path, 'rb').read()
            crlf = data.count(b'\r\n')
            lf = data.count(b'\n') - crlf
            checked += 1
            if crlf and lf:
                problems.append('%s  (%d CRLF, %d LF)' % (path, crlf, lf))
    for problem in problems:
        print(problem)
    print('\n%d file(s) checked; %d with mixed line endings.'
          % (checked, len(problems)))
    return 1 if problems else 0


if __name__ == '__main__':
    sys.exit(main())
