#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Report persisted fields that `copyWith` forgets, and flags it cannot carry.

`check_model_roundtrip.py` compares `toJson` with `fromJson`. That leaves a
hole the size of `copyWith`: a model can write a field to disk, read it back
and still lose it, because every update goes through `copyWith` and
`copyWith` builds a new object from its own arguments. A field missing from
that argument list is not a compile error when the constructor has a default:
the field quietly returns to the default on the next edit, and the edit is
what gets saved.

The second half is the `BrainItem` contract. `isFavorite` and `isDeleted` are
declared once, in the base class, so every subclass inherits them. A subclass
that accepts `super.isFavorite` but never stores the key claims a feature it
does not have. A subclass that does not accept the flag is a legitimate
choice for lists nobody favourites, and it is listed here with the reason so
that the choice is visible instead of looking like an oversight.

Usage:  python3 scripts/checks/check_copywith_propagation.py [root ...]
        python3 scripts/checks/check_copywith_propagation.py --selftest
"""
import os
import re
import sys

TO_JSON = re.compile(r'Map<String,\s*(?:dynamic|Object\??)>\s+toJson\s*\(\s*\)\s*'
                     r'(?:=>\s*)?\{')
COPY_WITH = re.compile(r'\b[\w<>?,\s]+?\s+copyWith\s*\(')
CLASS = re.compile(r'class\s+(\w+)\s+extends\s+BrainItem\b')
# Both quote styles: `finance_category_model.dart` writes every key with
# double quotes, and a single-quote pattern read it as a model that persists
# nothing at all — 8 keys left unchecked while the file looked clean.
ENTRY = re.compile(r"['\"]([A-Za-z_][A-Za-z0-9_]*)['\"]\s*:\s*(.+)")
IDENT = re.compile(r'[A-Za-z_][A-Za-z0-9_]*')
READ = r"\[\s*['\"]%s['\"]\s*\]"

# Subclasses that inherit `isFavorite` but do not carry it, with the reason.
NO_FAVORITE = {
    'lib/models/diary_entry.dart':
        'no screen offers a favourite action for a diary entry: nothing under '
        'lib/screen/diary/ reads the flag',
    'lib/models/finance_category_model.dart':
        'categories are seeded configuration (defaults()) managed from the '
        'finance screen; the favourite action there is on transactions only',
    'lib/models/monthly_budget.dart':
        'there is one budget per month (getBudgetForMonth) and no list to '
        'filter by favourite',
    'lib/models/recurring_transaction.dart':
        'recurrences are edited from their own screen, which has no favourite '
        'action',
    'lib/providers/library_provider.dart':
        'not a stored record: it keeps whole item models unchanged, so the '
        'concrete model copyWith decides this flag',
}

# Subclasses that inherit `isDeleted` but are not soft-deleted, with the reason.
NO_SOFT_DELETE = {
    'lib/models/diary_entry.dart':
        'an entry is removed after a confirmation dialog and its attachments '
        'are cleaned up; there is no trash for the diary',
    'lib/models/finance_category_model.dart':
        'a category is removed from the seeded list and nothing restores it',
    'lib/models/finance_transaction.dart':
        'deleted transactions move to the encrypted trash/ directory and use '
        'an in-memory undo; the model does not store an isDeleted flag',
    'lib/models/finance_asset.dart':
        'a holding is removed after confirmation and is not soft-deleted; '
        'there is no trash entry for assets',
    'lib/models/patrimony_snapshot.dart':
        'the valuation is a single record replaced by setPatrimonyValuation, '
        'not a soft-deletable list item',
    'lib/models/monthly_budget.dart':
        'setBudgetForMonth replaces the budget of that month; nothing deletes '
        'one',
    'lib/models/recurring_transaction.dart':
        'a recurrence is removed from its list and nothing restores it',
    'lib/providers/library_provider.dart':
        'not a stored record: it keeps whole item models unchanged, so the '
        'concrete model copyWith decides this flag',
}


def close(src, index, opener='{', closer='}'):
    """Index of the character that closes the one at `index`."""
    depth = 0
    for i in range(index, len(src)):
        if src[i] == opener:
            depth += 1
        elif src[i] == closer:
            depth -= 1
            if depth == 0:
                return i
    return -1


def entries(body):
    """Top-level `'key': value` entries of a map literal.

    Splitting on commas alone would cut `{'a': 1, 'b': f(x, y)}` in the middle
    of the call. Depth is tracked over brackets, braces, parentheses and
    strings so that only the commas of the outer map split anything.
    """
    chunks = []
    start = 0
    depth = 0
    quote = None
    i = 0
    while i < len(body):
        ch = body[i]
        if quote:
            if ch == '\\':
                i += 2
                continue
            if ch == quote:
                quote = None
        elif ch in "'\"":
            quote = ch
        elif ch in '([{':
            depth += 1
        elif ch in ')]}':
            depth -= 1
        elif ch == ',' and depth == 0:
            chunks.append(body[start:i])
            start = i + 1
        i += 1
    chunks.append(body[start:])
    return chunks


def persisted(body):
    """[(key, field)] for the fields a `toJson` body writes.

    The field is the leading identifier of the value, so `'date':
    date.toIso8601String()` is the field `date`. Values that start with a
    literal (`if (remind) 'remindOnDay': true`) have no field to carry and are
    skipped: the condition decides, not a copy.
    """
    found = []
    for chunk in entries(body):
        m = ENTRY.search(chunk)
        if not m:
            continue
        key, value = m.group(1), m.group(2).strip()
        ident = IDENT.match(value)
        if not ident:
            continue
        field = ident.group(0)
        if field in ('true', 'false', 'null', 'const'):
            continue
        # A constructor call or a helper, not a field of this object.
        if value[len(field):].lstrip().startswith('(') and field[0].isupper():
            continue
        found.append((key, field))
    return found


def copy_with_body(src):
    """Body of the first `copyWith`, either `{ ... }` or the built object."""
    m = COPY_WITH.search(src)
    if not m:
        return None
    end = close(src, m.end() - 1, '(', ')')
    if end == -1:
        return None
    rest = src[end + 1:]
    stripped = rest.lstrip()
    if stripped.startswith('=>'):
        after = end + 1 + (len(rest) - len(stripped)) + 2
        call = re.search(r'\w+\s*\(', src[after:])
        if not call:
            return None
        at = after + call.start()
        opened = src.index('(', at)
        return src[opened:close(src, opened, '(', ')') + 1]
    brace = src.find('{', end)
    if brace == -1:
        return None
    return src[brace:close(src, brace) + 1]


CLASS_DECL = re.compile(r'\bclass\s+(\w+)([^{]*)\{')


def classes(src):
    """[(name, extends-clause, body)] for every class in the file.

    Per class, not per file: `task.dart` holds `Task` and `SubTask` and both
    have their own `copyWith`. Measuring "the first `copyWith` against the
    first `toJson`" skipped the second class in silence, which is the same
    failure this check exists to catch, one level up.
    """
    found = []
    for m in CLASS_DECL.finditer(src):
        opened = m.end() - 1
        end = close(src, opened)
        if end == -1:
            continue
        found.append((m.group(1), m.group(2), m.start(), opened, end))
    out = []
    for name, decl, start, opened, end in found:
        body = src[opened:end + 1]
        # Drop the classes declared inside this one: they are measured on
        # their own, and the outer body would borrow their `toJson`.
        inner = [(o, e) for _, _, s2, o, e in found if s2 > start and e < end]
        for o, e in sorted(inner, reverse=True):
            body = body[:o - opened] + body[e - opened + 1:]
        out.append((name, decl, body))
    return out


def analyse(src, path=''):
    """Findings for one file, in the order they would appear in the code."""
    findings = []
    # The tables are keyed from `lib/`, so the check also works on a copy of the
    # tree (a mutation test, or a run from a subdirectory).
    key = path.replace(os.sep, '/')
    key = key[key.index('lib/'):] if 'lib/' in key else path
    for name, decl, body in classes(src):
        to_json = TO_JSON.search(body)
        copy_with = copy_with_body(body)
        if copy_with is not None and to_json:
            # Without the braces of the literal itself: `entries` splits on
            # the commas at depth zero, and the opening brace is depth one.
            for json_key, field in persisted(
                    body[to_json.end():close(body, to_json.end() - 1)]):
                if not re.search(r'\b%s\s*:' % re.escape(field), copy_with):
                    findings.append(
                        f'{path}: `{name}.copyWith` does not pass `{field}` '
                        f'(persisted as `{json_key}`): every update resets it '
                        f'to the default')
        if not re.search(r'\bextends\s+BrainItem\b', decl):
            continue
        for flag, allow, problem in (
            ('isFavorite', NO_FAVORITE, 'favourite'),
            ('isDeleted', NO_SOFT_DELETE, 'soft-delete'),
        ):
            carried = f'super.{flag}' in body
            if carried:
                written = bool(re.search(
                    r"['\"]%s['\"]\s*:" % flag,
                    body[to_json.end() - 1:] if to_json else ''))
                read = re.search(READ % flag, body)
                if not (written and read):
                    findings.append(
                        f'{path}: `{name}` takes `super.{flag}` but does not '
                        f'store it in {"toJson" if not written else "fromJson"}'
                        f': the {problem} flag disappears on reload')
            elif key not in allow:
                findings.append(
                    f'{path}: `{name}` inherits `{flag}` without '
                    f'`super.{flag}` and is not declared in '
                    f'{"NO_FAVORITE" if flag == "isFavorite" else "NO_SOFT_DELETE"}'
                    f': decide whether it can be set or record the reason')
    return findings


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
        findings.extend(analyse(src, path))
    return findings


SELFTEST_GOOD = '''
class Task extends BrainItem {
  final String title;

  Task({required super.id, this.title = '',
        super.isFavorite = false, super.isDeleted = false});

  Task copyWith({String? title}) => Task(
        id: id,
        title: title ?? this.title,
        isFavorite: isFavorite,
        isDeleted: isDeleted,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'isFavorite': isFavorite,
        'isDeleted': isDeleted,
      };

  factory Task.fromJson(Map<String, dynamic> json) => Task(
        id: json['id'],
        title: json['title'] ?? '',
        isFavorite: json['isFavorite'] ?? false,
        isDeleted: json['isDeleted'] ?? false,
      );
}
'''

# `title` is written to disk but not passed on: every edit loses it.
SELFTEST_LOSS = SELFTEST_GOOD.replace(
    '        title: title ?? this.title,\n', '')

# The constructor takes the flag, the file never stores it.
SELFTEST_UNSTORED = SELFTEST_GOOD.replace(
    "        'isFavorite': isFavorite,\n", '').replace(
    "isFavorite: json['isFavorite'] ?? false,", 'isFavorite: false,')

# A subclass that inherits the flag without carrying it, and says nothing.
SELFTEST_UNDECLARED = '''
class DiaryEntry extends BrainItem {
  final String title;

  DiaryEntry({required super.id, this.title = ''});

  DiaryEntry copyWith({String? title}) => DiaryEntry(
        id: id,
        title: title ?? this.title,
      );

  Map<String, dynamic> toJson() => {'id': id, 'title': title};
}
'''

# `finance_category_model.dart` writes every key with double quotes.
SELFTEST_DOUBLE = SELFTEST_GOOD.replace("'", '"')
# The key is stored, and `copyWith` does not pass it on.
SELFTEST_DOUBLE_LOSS = SELFTEST_DOUBLE.replace(
    '        title: title ?? this.title,\n', '')

# Block-bodied copyWith, the shape most models use.
SELFTEST_BLOCK = '''
class Note extends BrainItem {
  final String body;

  Note({required super.id, this.body = '',
        super.isFavorite = false, super.isDeleted = false});

  Note copyWith({String? body}) {
    return Note(
      id: id,
      body: body ?? this.body,
      isFavorite: isFavorite,
      isDeleted: isDeleted,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'body': body,
        'isFavorite': isFavorite,
        'isDeleted': isDeleted,
      };

  factory Note.fromJson(Map<String, dynamic> json) => Note(
        id: json['id'],
        body: json['body'] ?? '',
        isFavorite: json['isFavorite'] ?? false,
        isDeleted: json['isDeleted'] ?? false,
      );
}
'''


# Two classes in one file, the shape of `task.dart` (`Task` and `SubTask`).
SELFTEST_TWO = SELFTEST_GOOD + SELFTEST_BLOCK
SELFTEST_TWO_ONE_BAD = SELFTEST_GOOD + SELFTEST_LOSS


def selftest():
    fixtures = {
        'good.dart': (SELFTEST_GOOD, 0, 'lib/models/good.dart'),
        'loss.dart': (SELFTEST_LOSS, 1, 'lib/models/loss.dart'),
        'unstated.dart': (SELFTEST_UNSTORED, 1, 'lib/models/unstated.dart'),
        'undeclared.dart': (SELFTEST_UNDECLARED, 2, 'lib/models/undeclared.dart'),
        'block.dart': (SELFTEST_BLOCK, 0, 'lib/models/block.dart'),
        # Declared in the tables: inheriting without carrying is allowed.
        'declared.dart': (SELFTEST_UNDECLARED, 0, 'lib/models/diary_entry.dart'),
        'double.dart': (SELFTEST_DOUBLE, 0, 'lib/models/double.dart'),
        'double_loss.dart': (SELFTEST_DOUBLE_LOSS, 1, 'lib/models/double_loss.dart'),
        'two.dart': (SELFTEST_TWO, 0, 'lib/models/two.dart'),
        'two_one_bad.dart': (SELFTEST_TWO_ONE_BAD, 1, 'lib/models/two_one_bad.dart'),
    }
    cases = [
        ('copyWith carries every persisted field', 'good.dart'),
        ('a field left out of copyWith is reported', 'loss.dart'),
        ('a flag taken but never stored is reported', 'unstated.dart'),
        ('an undeclared subclass is reported twice', 'undeclared.dart'),
        ('a block-bodied copyWith is read', 'block.dart'),
        ('a declared subclass passes', 'declared.dart'),
        ('double-quoted keys are read', 'double.dart'),
        ('a loss behind double quotes is reported', 'double_loss.dart'),
        ('two classes in one file are both read', 'two.dart'),
        ('a loss in the second class is reported', 'two_one_bad.dart'),
    ]
    failures = 0
    for name, fixture in cases:
        src, expected, path = fixtures[fixture]
        found = len(analyse(src, path))
        ok = found == expected
        if not ok:
            failures += 1
        print(f"  {'ok ' if ok else 'FAIL'} {name}: {found} finding(s), "
              f"expected {expected}")
    print(f'selftest: {len(cases) - failures}/{len(cases)} ok')
    return 1 if failures else 0


def main():
    if '--selftest' in sys.argv[1:]:
        return selftest()
    roots = [a for a in sys.argv[1:] if not a.startswith('-')] or ['lib']
    findings = scan(roots)
    for finding in findings:
        print(finding)
    files = len(set(f.split(':')[0] for f in findings))
    print(f'{len(findings)} field(s) lost by copyWith or unstated BrainItem '
          f'flag(s), in {files} file(s).')
    return 1 if findings else 0


if __name__ == '__main__':
    sys.exit(main())
