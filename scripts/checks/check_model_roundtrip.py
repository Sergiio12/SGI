#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Report JSON round trips that lose a field.

`toJson` and `fromJson` are two hand-written lists of the same field names. When
they disagree the document still parses and nothing throws: a key that is
written and never read disappears the next time the app reads the file, and a
key that is read and never written is a branch that always takes its default.
Both are invisible in a test that round-trips an object in memory only if that
test compares the field, and invisible in the UI until the day someone restarts.

This compares every model's `toJson` with its `fromJson`, the same shape the
old settings export/import check used one level up.

Legacy keys are the legitimate case of "read but never written": documents from
older versions still carry them, so they are listed in ALLOW with the reason.

Usage:  python3 scripts/checks/check_model_roundtrip.py [root ...]
        python3 scripts/checks/check_model_roundtrip.py --selftest
"""
import os
import re
import sys

# Read by fromJson for backwards compatibility, never written by toJson.
ALLOW_READ = {
    ('lib/models/event_type_config.dart', 'color'):
        'older documents stored a colour literal instead of the preset name',
    ('lib/models/finance_transaction.dart', 'customCategory'):
        'split out of `category` after v2; re-joined by resolveCategory',
    ('lib/models/media_item.dart', 'tmdbId'):
        'renamed to externalId (Q-04); old documents still carry it',
    ('lib/models/media_item.dart', 'tmdbRating'):
        'renamed to externalRating (Q-04); old documents still carry it',
}

# Written for forward/backward format negotiation but constant by design; it is
# not a per-document value that must survive a round trip (fromJson ignores it
# and toJson always emits the current version).
ALLOW_WRITTEN = {
    ('lib/models/finance_transaction.dart', 'schemaVersion'):
        'constant format marker (2); fromJson accepts both versioned and legacy documents',
    ('lib/models/monthly_budget.dart', 'schemaVersion'):
        'constant format marker (2); fromJson accepts both versioned and legacy documents',
    ('lib/models/recurring_transaction.dart', 'schemaVersion'):
        'constant format marker (2); fromJson accepts both versioned and legacy documents',
}

TO_JSON = re.compile(r'Map<String,\s*(?:dynamic|Object\??)>\s+toJson\s*\(\s*\)\s*'
                     r'(?:=>\s*)?\{')
FROM_JSON = re.compile(r'factory\s+(\w+)\.fromJson\s*\(')
# Both quote styles: `finance_category_model.dart` writes every key with
# double quotes, and a single-quote pattern read it as a model with no keys at
# all — written and read both empty, so the file passed while being measured by
# nothing.
KEY = re.compile(r"['\"]([A-Za-z_][A-Za-z0-9_]*)['\"]\s*:")
READ = re.compile(r"\w+\s*\[\s*['\"]([A-Za-z_][A-Za-z0-9_]*)['\"]\s*\]")
# `_readRating(json, 'externalRating')`: a literal key passed next to the map.
# Deliberately narrow: `case 'done':` and `'done':` have the same shape as a
# map entry, so scanning every literal in the file produced fourteen phantom
# "read but never written" keys — the enum names of TaskStatus and
# ProjectStatus — the first time this ran.
HELPER_READ = re.compile(
    r"\(\s*(?:json|j|map|data|raw|source)\s*,\s*['\"]"
    r"([A-Za-z_][A-Za-z0-9_]*)['\"]")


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


def analyse(src):
    """(keys written and never read, keys read and never written) for one file.

    A key counts as read when it is read as `something['key']` or when it is
    passed as a literal to a helper that reads from the map
    (`_readRating(json, 'externalRating')`). Tested against the whole file
    minus the `toJson` bodies: the literal inside `toJson` says nothing about
    whether anybody reads it back.
    """
    written = set()
    for m in TO_JSON.finditer(src):
        written |= set(KEY.findall(brace(src, m.end() - 1)))
    if not written or not FROM_JSON.search(src):
        return None
    read = set(READ.findall(src)) | set(HELPER_READ.findall(src))
    return sorted(written - read), sorted(read - written)


def scan(roots):
    findings = []
    files = []
    for root in roots:
        if os.path.isfile(root):
            files.append(root)
            continue
        for dirpath, dirnames, filenames in os.walk(root):
            dirnames[:] = [d for d in dirnames if d not in ('.git', 'build')]
            files.extend(os.path.join(dirpath, f) for f in sorted(filenames)
                         if f.endswith('.dart'))
    for path in sorted(files):
        with open(path, encoding='utf-8') as fh:
            src = fh.read()
        if not TO_JSON.search(src):
            continue
        result = analyse(src)
        if result is None:
            continue
        lost, extra = result
        # Keyed from `lib/`, so the check also works on a copy of the tree.
        normalized = path.replace(os.sep, '/')
        where = normalized[normalized.index('lib/'):] if 'lib/' in normalized else path
        for key in lost:
            if (where, key) in ALLOW_WRITTEN:
                continue
            findings.append(f'{path}: {key} is written by toJson and never '
                            f'read back: it disappears on the next load')
        for key in sorted(extra):
            if (where, key) in ALLOW_READ:
                continue
            findings.append(f'{path}: {key} is read from JSON and never '
                            f'written: that branch always takes its default')
    return findings


SELFTEST_GOOD = '''
class Task {
  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        if (isDone) 'isDone': true,
      };
  factory Task.fromJson(Map<String, dynamic> json) => Task(
        id: json['id'],
        title: json['title'],
        isDone: json['isDone'] ?? false,
      );
}

class Legacy {
  // Reads a key it never writes: only legitimate for old documents, which is
  // why it needs an ALLOW entry with a reason.
  factory Legacy.fromJson(Map<String, dynamic> json) => Legacy(
        id: json['id'],
        name: json['name'] ?? '',
      );
  Map<String, dynamic> toJson() => {'id': id, 'name': name};
}
'''

# `isDone` is written but never read: the flag vanishes on reload.
SELFTEST_LOST = SELFTEST_GOOD.replace(
    "isDone: json['isDone'] ?? false,", "isDone: false,")

# `nickname` is read but nobody writes it.
SELFTEST_EXTRA = SELFTEST_GOOD.replace(
    "name: json['name'] ?? '',", "name: json['name'] ?? json['nickname'] ?? '',")

# A helper that reads a key nobody writes, in the shape media_item uses.
SELFTEST_HELPER = SELFTEST_GOOD + """
class Media {
  factory Media.fromJson(Map<String, dynamic> json) => Media(
        rating: _readRating(json, 'externalRating'),
      );
  Map<String, dynamic> toJson() => {'externalRating': rating};
  static double? _readRating(Map<String, dynamic> map, String key) => map[key];
}
"""

SELFTEST_NESTED = '''
class Rule {
  factory Rule.fromJson(Map<String, dynamic> json) => Rule(
        every: json['every'],
        unit: json['unit'],
      );
  Map<String, dynamic> toJson() => {'every': every, 'unit': unit};
}
'''


# `finance_category_model.dart` writes its keys with double quotes.
SELFTEST_DOUBLE = '''
class Category {
  Map<String, dynamic> toJson() => {
        "id": id,
        "name": name,
        "tags": tags,
      };
  factory Category.fromJson(Map<String, dynamic> json) => Category(
        id: json["id"],
        name: json["name"],
        tags: List<String>.from(json["tags"] ?? []),
      );
}
'''

# The same file, with a key that is written and never read.
SELFTEST_DOUBLE_LOST = SELFTEST_DOUBLE.replace(
    '        "tags": tags,\n', '')


def selftest():
    cases = [
        ('good', SELFTEST_GOOD, 0),
        ('lost field', SELFTEST_LOST, 1),
        ('ghost read', SELFTEST_EXTRA, 1),
        ('nested model', SELFTEST_NESTED, 0),
        ('read through a helper', SELFTEST_HELPER, 0),
        ('double-quoted keys', SELFTEST_DOUBLE, 0),
        ('double-quoted lost key', SELFTEST_DOUBLE_LOST, 1),
    ]
    failures = 0
    for name, src, expected in cases:
        lost, extra = analyse(src) or ([], [])
        found = len(lost) + len(extra)
        ok = found == expected
        if not ok:
            failures += 1
        print(f"  {'ok ' if ok else 'FAIL'} {name}: {found} problem(s), "
              f"expected {expected}" + ('' if ok else f' -> {lost} {extra}'))
    print(f'selftest: {len(cases) - failures}/{len(cases)} ok')
    return 1 if failures else 0


def main():
    if '--selftest' in sys.argv[1:]:
        return selftest()
    roots = [a for a in sys.argv[1:] if not a.startswith('-')] or ['lib']
    findings = scan(roots)
    for finding in findings:
        print(finding)
    print(f'{len(findings)} field(s) lost or never written, in '
          f'{len(set(f.split(":")[0] for f in findings))} file(s).')
    return 1 if findings else 0


if __name__ == '__main__':
    sys.exit(main())
