#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Audit the ARB files and the committed generated localizations.

`flutter gen-l10n` regenerates the Dart files in CI, so the ARB files are the
contract. This checks the things a compile would not catch:

  * the two ARBs declare the same keys in the same order (a missing or
    reordered key makes the languages drift apart silently),
  * no key is declared twice in one file (JSON keeps the last one only),
  * every `{placeholder}` in a value is declared in its `@key` metadata,
  * the Spanish value uses exactly the placeholders of the English one: a
    `{count}` that only appears in English, or a `{cont}` typo, renders the
    literal braces or loses the number, and `gen-l10n` does not complain,
  * every key has a generated member in the abstract API and in both
    implementations, exactly once.

Usage:  python3 scripts/checks/audit_arb.py [repoRoot]
"""
import collections
import json
import os
import re
import sys


def main() -> int:
    root = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(
        os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    arb = ('lib/l10n/app_en.arb', 'lib/l10n/app_es.arb')
    paths = [os.path.join(root, p) for p in arb]
    problems = []

    for path in paths:
        raw = open(path, encoding='utf-8').read()
        names = re.findall(r'^  "([^"]+)":', raw, re.M)
        dupes = sorted(k for k, n in collections.Counter(names).items() if n > 1)
        if dupes:
            problems.append('%s: duplicated key(s) %s' % (os.path.basename(path), dupes))
        try:
            json.loads(raw)
        except ValueError as exc:
            problems.append('%s: invalid JSON (%s)' % (os.path.basename(path), exc))

    en, es = (json.load(open(p, encoding='utf-8')) for p in paths)
    if list(en.keys()) != list(es.keys()):
        problems.append('app_en.arb and app_es.arb key order differ')

    keys = [k for k in en if not k.startswith('@')]
    for key in keys:
        declared = sorted((en.get('@' + key) or {}).get('placeholders', {}).keys())
        used = sorted(set(re.findall(r'\{(\w+)\}', en[key])))
        if used != declared:
            problems.append('%s: value uses %s but metadata declares %s'
                            % (key, used, declared))
        es_used = sorted(set(re.findall(r'\{(\w+)\}', es.get(key, ''))))
        if es_used != used:
            problems.append('%s: app_es.arb uses %s but app_en.arb uses %s'
                            % (key, es_used, used))

    generated = ('lib/l10n/app_localizations.dart',
                 'lib/l10n/app_localizations_en.dart',
                 'lib/l10n/app_localizations_es.dart')
    for rel in generated:
        text = open(os.path.join(root, rel), encoding='utf-8').read()
        members = (re.findall(r'\bString\s+get\s+(\w+)\s*;', text)
                   + re.findall(r'\bString\s+get\s+(\w+)\s*=>', text)
                   + re.findall(r'\bString\s+(\w+)\s*\(', text))
        dupes = sorted(k for k, n in collections.Counter(members).items() if n > 1)
        if dupes:
            problems.append('%s: duplicated member(s) %s' % (os.path.basename(rel), dupes))
        missing = [k for k in keys if k not in members]
        if missing:
            problems.append('%s: missing %d member(s), e.g. %s'
                            % (os.path.basename(rel), len(missing), missing[:4]))

    for problem in problems:
        print(problem)
    print('\n%d key(s) in %d ARB file(s); %d problem(s).'
          % (len(keys), len(paths), len(problems)))
    return 1 if problems else 0


if __name__ == '__main__':
    sys.exit(main())
