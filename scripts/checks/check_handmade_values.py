#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Dates, times and money built by hand in the UI ignore a formatting setting.

The app lets the user pick the order of a numeric date in Ajustes > Región
(`dd/MM/yyyy`, `MM/dd/yyyy` or `yyyy-MM-dd`, see `FormatPrefs.datePattern`) and
between a 24-hour and a 12-hour clock (`FormatPrefs.timePattern`). A screen
that composes `'${d.day}/${d.month}/${d.year}'` renders the same thing no
matter what was picked, and the reader of `03/04/2026` cannot tell whether
that is April 3rd or March 4th.

Eight dates had accumulated (dashboard metrics, three trip screens and the
parking sheet; plus one `_formatFullDate` that rebuilt the padding by hand) and
six money labels glued the currency symbol in front of the number with
`toStringAsFixed`, ignoring `moneySymbolPosition`.

The rules are deliberately narrow:

* one line that interpolates at least two of `day`/`month`/`year`/`hour`/
  `minute` is building a date or a time by hand;
* an hour interpolation followed by `:00` (or `:30`, ...) is gluing minutes on;
* a string literal with a clock pattern (`HH`, `h:mm`) spells out the clock;
* a currency symbol next to `toStringAsFixed` on the same line builds money.

Only `lib/screen/` and `lib/widgets/` are scanned, because
`'${now.year}${_pad(now.month, 2)}'` is a storage key or a log file name and
must NOT follow the reader's preference. Correct: `FormatPrefs.formatDate`,
`formatTime`, `formatMoney` and `formatMoneyWhole`.

Limitation, in line with the other text-based gates: it looks at one line at a
time. An interpolation spread over several lines would slip through; there are
none today, and a single-line date is what everyone writes.

Usage:
    python3 scripts/checks/check_handmade_values.py
    python3 scripts/checks/check_handmade_values.py --selftest
    python3 scripts/checks/check_handmade_values.py --list
"""
import argparse
import os
import re
import sys

ROOTS = ('lib/screen', 'lib/widgets')

# `'${d.day}/${d.month}/${d.year}'` — each field is read through a `${...}`.
INTERPOLATED = re.compile(
    r'\$\{[^{}]*\.(day|month|year|hour|minute)\b[^{}]*\}')
# `'$day/$month/$year'` — after pulling the pieces into locals.
BARE = re.compile(r'\$(day|month|year|hour|minute)\b')
# `'${h.toString().padLeft(2, '0')}:00'` — an hour with the minutes glued on.
HOUR_AND_MINUTES = re.compile(
    r'\$\{(?:[^{}]*[Hh]our|h\.|hour\.)[^{}]*\}:\d\d')
# Any literal that spells out the clock (`DateFormat('dd MMM yyyy, HH:mm')`,
# `_date('dd MMM, HH:mm')`) instead of asking `FormatPrefs.timePattern`. A
# pattern built from the preference (`'${FormatPrefs.datePattern} HH:mm:ss'`)
# still carries `HH`, so it would match; ALLOW below is what keeps it.
FIXED_CLOCK = re.compile(r"'[^']*(?:HH|hh|h:mm)[^']*'")
# `'$cur${amount.toStringAsFixed(0)}'` (and the `currencySymbol + ...` form):
# the symbol is glued in front, whatever `moneySymbolPosition` says.
HAND_MADE_MONEY = re.compile(
    r"(?:\bcur\b|\$cur\b|\$currency\b|\$symbol\b|currencySymbol)"
    r"[^\n]*toStringAsFixed")
# `NumberFormat.currency(locale: ...)` reads as the *right* thing and is not:
# it ignores `moneySymbolPosition` and `moneyDecimals`, so one screen showed
# "1.234,57 €" while the rest of the app showed "€1234.57".
FOREIGN_MONEY_FORMAT = re.compile(r'\bNumberFormat\.currency\s*\(')

SELFTEST = [
    ("Text('${d.day}/${d.month}/${d.year}'),", 1),
    ("Text('${d.day}'),", 0),
    ("Text('${FormatPrefs.formatDate(d)}'),", 0),
    ("final key = '${d.year}-${d.month}';", 1),
    ("Text('$day/$month/$year'),", 1),
    ("Text('$day'),", 0),
    ("Text('${d.day}/${d.year}'),", 1),
    ("// Text('${d.day}/${d.month}/${d.year}'),", 0),
    ("Text('${start.day}/${start.month}/${start.year} - "
     "${end.day}/${end.month}/${end.year}'),", 1),
    ("Text('${e.$1}/${e.$2}'),", 0),
    # Times have the same problem: the clock is a setting too.
    ("Text('$hour:$minute'),", 1),
    ("Text('${h.toString().padLeft(2, '0')}:00'),", 1),
    ("Text('${FormatPrefs.formatTime(t)}'),", 0),
    ("DateFormat('dd MMM yyyy, HH:mm'),", 1),
    ("_date('dd MMM, HH:mm'),", 1),
    ("Text('2 h'),", 0),
    ("DateFormat(FormatPrefs.timePattern),", 0),
    ("DateFormat('${FormatPrefs.datePattern} HH:mm:ss'),", 0),
    # Money: the symbol goes before or after depending on the preference.
    ("Text('$cur${amount.toStringAsFixed(0)}'),", 1),
    ("Text(currencySymbol + total.toStringAsFixed(2)),", 1),
    ("Text(FormatPrefs.formatMoneyWhole(amount, symbol: cur)),", 0),
    ("Text(FormatPrefs.formatMoney(amount, symbol: cur)),", 0),
    ("NumberFormat.currency(locale: locale).format(amount),", 1),
    ("Text(NumberFormat.decimalPattern(locale).format(amount)),", 0),
]


# A diagnostic log wants a fixed 24-hour clock with seconds: the reader is
# comparing two lines of the same file, not telling the time on a wall.
ALLOW = [
    (re.compile(r'HH:mm:ss'), 'log timestamps keep seconds and a fixed clock'),
]


def findings_in(src):
    """Yield (line_number, line, reason) for each hand-built date or time."""
    for number, line in enumerate(src.split('\n'), 1):
        code = line.split('//')[0]
        fields = set(INTERPOLATED.findall(code)) | set(BARE.findall(code))
        if len(fields) >= 2:
            yield number, line.strip(), ','.join(sorted(fields))
            continue
        if HOUR_AND_MINUTES.search(code):
            yield number, line.strip(), 'hour + fixed minutes'
            continue
        fixed = FIXED_CLOCK.search(code)
        if fixed and not any(p.search(code) for p, _ in ALLOW):
            yield number, line.strip(), 'fixed clock pattern'
            continue
        if HAND_MADE_MONEY.search(code):
            yield number, line.strip(), 'symbol glued to the amount'
            continue
        if FOREIGN_MONEY_FORMAT.search(code):
            yield number, line.strip(), 'money formatted outside FormatPrefs'


def iterate(roots):
    for root in roots:
        for folder, _, files in os.walk(root):
            for name in sorted(files):
                if name.endswith('.dart'):
                    yield os.path.join(folder, name)


def selftest():
    failures = []
    for snippet, expected in SELFTEST:
        got = len(list(findings_in(snippet)))
        if got != expected:
            failures.append('%-60s expected %d, got %d'
                            % (snippet, expected, got))
    return failures


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--selftest', action='store_true')
    parser.add_argument('--list', action='store_true')
    parser.add_argument('roots', nargs='*', help='default: lib/screen lib/widgets')
    args = parser.parse_args()

    if args.selftest:
        failures = selftest()
        print('\n'.join(failures) if failures
              else 'selftest: %d/%d snippets classified correctly.'
                   % (len(SELFTEST), len(SELFTEST)))
        return 1 if failures else 0

    roots = args.roots or [r for r in ROOTS if os.path.isdir(r)]
    findings = 0
    checked = 0
    for path in iterate(roots):
        checked += 1
        with open(path, encoding='utf-8', errors='replace') as handle:
            for number, line, fields in findings_in(handle.read()):
                findings += 1
                if args.list:
                    print('HANDMADE-VALUE %s:%d  [%s] %s'
                          % (path, number, fields, line))
    print('\nHand-built values: %d finding(s) in %d file(s).' % (findings, checked))
    return 1 if findings else 0


if __name__ == '__main__':
    sys.exit(main())
