#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Check that every relative import in lib/ and test/ resolves to a real file.

A typo here is a compile error (`uri_does_not_exist`) that only shows up when
the analyzer or a build runs, so it is worth catching with a plain script.

Usage:  python3 scripts/checks/check_imports.py [repoRoot]
"""
import os
import re
import sys

IMPORT = re.compile(r"^\s*(?:import|export|part)\s+'([^']+)';", re.M)


def dart_files(root):
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = [d for d in dirnames if d not in ('.git', 'build', '.dart_tool')]
        for name in sorted(filenames):
            if name.endswith('.dart'):
                yield os.path.join(dirpath, name)


def main() -> int:
    root = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(
        os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    problems = []
    checked = 0
    for directory in ('lib', 'test'):
        base = os.path.join(root, directory)
        if not os.path.isdir(base):
            continue
        for path in dart_files(base):
            src = open(path, encoding='utf-8', errors='replace').read()
            for match in IMPORT.finditer(src):
                target = match.group(1)
                if target.startswith(('dart:', 'package:')):
                    continue
                checked += 1
                resolved = os.path.normpath(os.path.join(os.path.dirname(path), target))
                if not os.path.exists(resolved):
                    problems.append('%s:%d -> %s'
                                    % (os.path.relpath(path, root),
                                       src[:match.start()].count('\n') + 1, target))
    for problem in problems:
        print(problem)
    print('\n%d relative import(s) checked; %d broken.'
          % (checked, len(problems)))
    return 1 if problems else 0


if __name__ == '__main__':
    sys.exit(main())
