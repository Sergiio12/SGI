#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Static checks for the two API-shape mistakes that the analyzer caught in this
project but the rest of `scripts/checks/` could not see:

  L10N-KIND         `String get foo;` in one place and `String foo()` in another
                    (analyzer: conflicting_field_and_method), or a getter used
                    as `l10n.foo()` and a method used as a bare `l10n.foo`
                    (analyzer: non_function_invocation /
                    argument_type_not_assignable `String Function()`).
  LOGGER-POSITIONAL `AppLogger().error(msg, e, st)`: the public methods take the
                    error and the stack by name (analyzer:
                    extra_positional_arguments_could_be_named).

Usage:  python3 scripts/checks/check_api_usage.py <root>
Exit code 1 when anything is reported.
"""
import os
import re
import sys

LOG_LEVELS = ('debug', 'info', 'warning', 'error')
# Public AppLogger methods take only `message` positionally.
LOG_NAMED_ONLY = True


def read(path):
    with open(path, encoding='utf-8') as fh:
        return fh.read()


def l10n_members(root):
    """Member kind of every localized string, from the generated API class."""
    api = read(os.path.join(root, 'lib/l10n/app_localizations.dart'))
    getters = set(m.group(1) for m in re.finditer(r'^\s*String get (\w+);', api, re.M))
    methods = {}
    for m in re.finditer(r'^\s*String (\w+)\(([^)]*)\);', api, re.M):
        args = [a for a in (x.strip() for x in m.group(2).split(',')) if a]
        methods[m.group(1)] = len(args)
    return getters, methods


def impl_kinds(root):
    out = {}
    for name in ('en', 'es'):
        text = read(os.path.join(root, 'lib/l10n/app_localizations_%s.dart' % name))
        getters = set(m.group(1) for m in re.finditer(r'^\s*String get (\w+) =>', text, re.M))
        methods = set(m.group(1) for m in re.finditer(r'^\s*String (\w+)\([^)]*\)\s*\{', text, re.M))
        out[name] = (getters, methods)
    return out


def dart_files(root, sub='lib'):
    for base, dirs, files in os.walk(os.path.join(root, sub)):
        dirs[:] = [d for d in dirs if d not in ('l10n', '.dart_tool')]
        for f in sorted(files):
            if f.endswith('.dart'):
                yield os.path.join(base, f)


def split_args(inner):
    """Top level comma separated arguments, strings preserved."""
    args, depth, cur, i = [], 0, '', 0
    while i < len(inner):
        c = inner[i]
        if c in '([{':
            depth += 1
        elif c in ')]}':
            depth -= 1
        if c == ',' and depth == 0:
            args.append(cur)
            cur = ''
        else:
            cur += c
        if c in '\'"':
            q = c
            i += 1
            while i < len(inner) and inner[i] != q:
                if inner[i] == '\\':
                    i += 1
                i += 1
        i += 1
    args.append(cur)
    return [a for a in (x.strip() for x in args) if a]


def call_args(text, open_paren):
    """Text between the parenthesis at `open_paren` and its match."""
    depth, i = 0, open_paren
    while i < len(text):
        c = text[i]
        if c in '([{':
            depth += 1
        elif c in ')]}':
            depth -= 1
            if depth == 0:
                break
        elif c in '\'"':
            q = c
            i += 1
            while i < len(text) and text[i] != q:
                if text[i] == '\\':
                    i += 1
                i += 1
        i += 1
    return text[open_paren + 1:i]


def l10n_aliases(text):
    """Local variables holding the localizations object."""
    names = {'AppLocalizations.of'}  # used through `.NAME`
    for m in re.finditer(r'(?:final|var|const)\s+(\w+)\s*=\s*AppLocalizations\.of\s*\(', text):
        names.add(m.group(1))
    return names


def check_usage(root, getters, methods, problems):
    for path in dart_files(root):
        text = read(path)
        aliases = l10n_aliases(text)
        pattern = re.compile(
            r'(?:%s)\.(\w+)' % '|'.join(re.escape(a) for a in sorted(aliases, key=len, reverse=True)))
        for m in pattern.finditer(text):
            name = m.group(1)
            after = text[m.end():m.end() + 1]
            rest = text[m.end():].lstrip()
            if name in getters:
                if after == '(':
                    problems.append(('L10N-KIND', path, m.start(),
                                     "'%s' is a getter but is called as a method" % name))
            elif name in methods:
                if after != '(':
                    problems.append(('L10N-KIND', path, m.start(),
                                     "'%s' is a method (takes %d argument(s)) but is used as a value"
                                     % (name, methods[name])))
                else:
                    total = len(split_args(call_args(text, text.index('(', m.end()))))
                    if total != methods[name]:
                        problems.append(('L10N-ARITY', path, m.start(),
                                         "'%s' takes %d argument(s) but is called with %d"
                                         % (name, methods[name], total)))


def check_logger(root, problems):
    for path in dart_files(root):
        text = read(path)
        for m in re.finditer(r'AppLogger\(\)\.(%s)\(' % '|'.join(LOG_LEVELS), text):
            start = m.end() - 1
            for extra in split_args(call_args(text, start))[1:]:
                if not re.match(r'^[\w_]+\s*:', extra):
                    problems.append(('LOGGER-POSITIONAL', path, start,
                                     'AppLogger().%s takes the error and stack by name, got %r'
                                     % (m.group(1), extra[:40])))


def main():
    root = sys.argv[1] if len(sys.argv) > 1 else '.'
    problems = []

    getters, methods = l10n_members(root)
    kinds = impl_kinds(root)
    for lang, (impl_getters, impl_methods) in kinds.items():
        for name in sorted(getters & impl_methods):
            problems.append(('L10N-KIND', 'lib/l10n/app_localizations.dart', 0,
                             "'%s' is a getter in the API but a method in the %s implementation" % (name, lang)))
        for name in sorted(set(methods) & impl_getters):
            problems.append(('L10N-KIND', 'lib/l10n/app_localizations.dart', 0,
                             "'%s' is a method in the API but a getter in the %s implementation" % (name, lang)))
        for name in sorted(impl_methods - set(methods)):
            problems.append(('L10N-KIND', 'lib/l10n/app_localizations_%s.dart' % lang, 0,
                             "'%s' is not declared in the API" % name))
        for name in sorted(impl_getters - getters):
            problems.append(('L10N-KIND', 'lib/l10n/app_localizations_%s.dart' % lang, 0,
                             "'%s' is not declared in the API" % name))

    if not problems:
        check_usage(root, getters, methods, problems)
        check_logger(root, problems)

    for kind, path, pos, message in problems:
        line = ''
        if pos:
            line = ': %d' % (read(path)[:pos].count('\n') + 1)
        print('%s %s%s  %s' % (kind, path, line, message))
    print('%d issue(s) across %d localized string(s) and %d method(s)'
          % (len(problems), len(getters), len(methods)))
    return 1 if problems else 0


if __name__ == '__main__':
    sys.exit(main())
