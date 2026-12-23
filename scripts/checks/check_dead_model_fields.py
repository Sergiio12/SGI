#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Report persisted model fields that nothing reads.

A field that is written to disk, read back, copied in `copyWith` and never used
by anything else costs bytes in every document and, worse, describes a feature
that does not exist. `MonthlyBudget.categoryLimits` was the clearest case: a
per-category budget that no screen sets, shows or enforces. It survived every
review because it round-tripped perfectly, and a round-trip is exactly what
`check_model_roundtrip.py` measures.

The rule: a field is used when its name appears somewhere that is not the
boilerplate every field carries — the declaration, `this.name`, a named
argument or parameter, a JSON key. Anything else counts, in the same file or
elsewhere, so a field that only `nextOccurrence()` reads is used and a field
that only `copyWith`/`toJson`/`fromJson` touch is dead.

Usage:  python3 scripts/checks/check_dead_model_fields.py [root ...]
        python3 scripts/checks/check_dead_model_fields.py --selftest
"""
import os
import re
import sys

FIELD = re.compile(r'^\s*final\s+[\w<>?,\s]+?\s+(\w+);\s*$', re.M)

# Fields that are only carried between documents on purpose, with the reason.
ALLOW = {}


def is_boilerplate(line, field):
    name = re.escape(field)
    # A declaration or a parameter: a type, a space, the name and the end of the
    # line (with an optional `= default` and comma). Without this, the
    # `Map<String, double>? categoryLimits,` line of a multi-line `copyWith`
    # signature counted as a use and the field looked alive.
    if re.match(r'^\s*(?:const\s+|final\s+)?[\w<>?,\[\]\s\.?]+\s+%s'
                r'\s*(?:=\s*[^,;]*)?[,;]?\s*$' % name, line):
        return True
    if re.search(r'\bthis\.%s\b' % name, line):
        return True                                            # initializer
    if re.search(r'[\w\]\)]\s*\[\s*["\']%s["\']\s*\]' % name, line):
        return True                                            # json read
    if re.search(r'["\']%s["\']\s*:' % name, line):
        return True                                            # json key
    if re.search(r'(?<![\w.])%s\s*:' % name, line):
        return True                                # named argument/parameter
    if re.match(r'\s*%s\s*,\s*$' % name, line):
        return True                                            # positional arg
    return False


def used_in(src, field):
    pattern = re.compile(r'\b%s\b' % re.escape(field))
    for line in src.splitlines():
        if pattern.search(line) and not is_boilerplate(line, field):
            return True
    return False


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


def scan(model_roots, usage_roots=('lib', 'test')):
    """[(path, field)] for fields nobody reads."""
    usage = {}
    for path in collect(usage_roots):
        with open(path, encoding='utf-8') as fh:
            usage[path] = fh.read()

    findings = []
    for path in collect(model_roots):
        with open(path, encoding='utf-8') as fh:
            src = fh.read()
        for field in sorted(set(FIELD.findall(src))):
            pattern = re.compile(r'\b%s\b' % re.escape(field))
            if used_in(src, field):
                continue
            if any(pattern.search(text) for other, text in usage.items()
                   if os.path.normcase(other) != os.path.normcase(path)):
                continue
            if (path, field) in ALLOW:
                continue
            findings.append((path, field))
    return findings


SELFTEST_MODELS = {
    'lib/models/used.dart': '''
class Used {
  final String id;
  final bool flag;
  final List<int> weekdays;
  Used({required this.id, this.flag = false, this.weekdays = const []});
  bool matches(DateTime d) => weekdays.contains(d.weekday);
  Map<String, dynamic> toJson() => {'id': id, 'flag': flag, 'weekdays': weekdays};
  factory Used.fromJson(Map<String, dynamic> json) => Used(
        id: json['id'], flag: json['flag'] ?? false,
        weekdays: List<int>.from(json['weekdays'] ?? []));
}
''',
    'lib/models/unused.dart': '''
class Unused {
  final String id;
  final Map<String, double> limits;
  Unused({required this.id, this.limits = const {}});
  Unused copyWith({
    Map<String, double>? limits,
  }) =>
      Unused(id: id, limits: limits ?? this.limits);
  Map<String, dynamic> toJson() => {'id': id, 'limits': limits};
  factory Unused.fromJson(Map<String, dynamic> json) => Unused(
        id: json['id'],
        limits: (json['limits'] as Map<String, dynamic>?)
                ?.map((k, v) => MapEntry(k, (v as num).toDouble())) ?? {});
}
''',
}

SELFTEST_USAGE = {
    'lib/screen/consumer.dart': '''
void show(Used used) {
  print(used.flag);
}
''',
}


def selftest():
    import tempfile
    failures = 0
    with tempfile.TemporaryDirectory() as tmp:
        for name, body in {**SELFTEST_MODELS, **SELFTEST_USAGE}.items():
            path = os.path.join(tmp, name)
            os.makedirs(os.path.dirname(path), exist_ok=True)
            with open(path, 'w', encoding='utf-8') as fh:
                fh.write(body)
        findings = scan([os.path.join(tmp, 'lib/models')],
                        [os.path.join(tmp, 'lib')])
    reported = {field for _, field in findings}
    cases = [
        ('a field read elsewhere is used', 'flag' not in reported, 'flag'),
        ('a field read by its own model is used',
         'weekdays' not in reported, 'weekdays'),
        ('a field only round-tripped is reported', 'limits' in reported, 'limits'),
        ('the id everyone reads is used', 'id' not in reported, 'id'),
    ]
    for name, ok, _ in cases:
        if not ok:
            failures += 1
        print(f"  {'ok ' if ok else 'FAIL'} {name}")
    print(f'selftest: {len(cases) - failures}/{len(cases)} ok')
    return 1 if failures else 0


def main():
    if '--selftest' in sys.argv[1:]:
        return selftest()
    roots = [a for a in sys.argv[1:] if not a.startswith('-')] or ['lib/models']
    findings = scan(roots)
    for path, field in findings:
        print(f'{path}: `{field}` is stored, round-tripped and never read')
    print(f'{len(findings)} dead model field(s).')
    return 1 if findings else 0


if __name__ == '__main__':
    sys.exit(main())
