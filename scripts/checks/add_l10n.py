#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Append new localization keys to the ARBs **and** to the generated Dart files.

The real pipeline is `flutter gen-l10n` (see `l10n.yaml`), which regenerates
`lib/l10n/app_localizations*.dart` from `lib/l10n/app_{en,es}.arb`. CI does
that, but when working without the Flutter SDK the generated files have to be
kept in sync by hand, otherwise the code does not compile locally and the
`scripts/checks/` suite reports phantom problems. This script does exactly
that: it appends the ARB entries (with `@key` metadata when there are
placeholders) and the matching getter/method in the abstract class plus both
implementations, using the same shapes `gen-l10n` produces.

Usage:
    python3 add_l10n.py <repoRoot> <spec.json>

Spec file: a JSON object mapping key -> value, where value is either a plain
object or `{"en": ..., "es": ..., "placeholders": {"count": "int"}}`.
Placeholders must be declared explicitly so the generated signatures are right
(`String` unless stated otherwise).

Safety: aborts when a key already exists, when the two ARBs disagree on key
order, and re-verifies (JSON parses, keys unique, key list grows by exactly the
number of new keys, dartparse clean) before reporting success.
"""
import json
import os
import re
import subprocess
import sys
from collections import OrderedDict

DART_ESCAPES = (('\\', '\\\\'), ("'", "\\'"), ('$', '\\$'),
                ('\n', '\\n'), ('\r', '\\r'), ('\t', '\\t'))


def dart_escape(text: str) -> str:
    for raw, escaped in DART_ESCAPES:
        text = text.replace(raw, escaped)
    return text


def dart_literal(value: str, params) -> str:
    """Dart string literal for `value`, turning `{name}` into interpolation."""
    if not params:
        return "'" + dart_escape(value) + "'"
    parts = re.split(r'\{(\w+)\}', value)
    out = []
    for index, part in enumerate(parts):
        if index % 2 == 1:
            if part not in params:
                raise SystemExit('placeholder {%s} not declared in %r' % (part, value))
            out.append('$' + part)
        else:
            out.append(dart_escape(part))
    return "'" + ''.join(out) + "'"


def signature(key: str, params) -> str:
    if not params:
        return 'String get %s;' % key
    args = ', '.join('%s %s' % (params[name], name) for name in params)
    return 'String %s(%s);' % (key, args)


def implementation(key: str, value: str, params) -> str:
    if not params:
        return "  @override\n  String get %s => %s;\n" % (key, dart_literal(value, params))
    args = ', '.join('%s %s' % (params[name], name) for name in params)
    return ("  @override\n  String %s(%s) {\n    return %s;\n  }\n"
            % (key, args, dart_literal(value, params)))


def arb_entry(key: str, spec, en: bool) -> str:
    value = spec['en'] if en else spec['es']
    chunk = '  %s: %s' % (json.dumps(key), json.dumps(value, ensure_ascii=False))
    if spec.get('placeholders'):
        meta = OrderedDict([('placeholders', OrderedDict(
            (name, OrderedDict([('type', typ)]))
            for name, typ in spec['placeholders'].items()))])
        lines = json.dumps(meta, ensure_ascii=False, indent=2).split('\n')
        chunk += ',\n  %s: %s' % (json.dumps('@' + key), lines[0])
        for line in lines[1:]:
            chunk += '\n  ' + line
    return chunk


def append_to_arb(path: str, specs) -> None:
    text = open(path, encoding='utf-8').read()
    index = text.rstrip().rfind('}')
    head = text[:index].rstrip()
    tail = text[index:].lstrip()
    if not head.endswith(','):
        head += ','
    chunks = [arb_entry(key, spec, path.endswith('_en.arb')) for key, spec in specs]
    entries = ',\n'.join(chunks)
    new = head + '\n' + entries + '\n' + tail + '\n'
    open(path, 'w', encoding='utf-8').write(new)


def insert_before_class_end(path: str, block: str) -> None:
    """Insert `block` right before the closing brace of the *first* class."""
    text = open(path, encoding='utf-8').read()
    start = text.index('abstract class AppLocalizations')
    end = text.index('\n}', start)
    new = text[:end] + '\n' + block.rstrip('\n') + text[end:]
    open(path, 'w', encoding='utf-8').write(new)


def insert_before_file_end(path: str, block: str) -> None:
    text = open(path, encoding='utf-8').read()
    end = text.rstrip().rfind('}')
    new = text[:end].rstrip('\n') + '\n\n' + block.rstrip('\n') + '\n' + text[end:]
    open(path, 'w', encoding='utf-8').write(new)


def main() -> int:
    if len(sys.argv) != 3:
        print(__doc__)
        return 2
    root = sys.argv[1]
    spec = json.load(open(sys.argv[2], encoding='utf-8'))
    specs = list(spec.items())

    en_path = os.path.join(root, 'lib/l10n/app_en.arb')
    es_path = os.path.join(root, 'lib/l10n/app_es.arb')
    en = json.load(open(en_path, encoding='utf-8'))
    es = json.load(open(es_path, encoding='utf-8'))

    if list(en) != list(es):
        raise SystemExit('ARB key order differs between en and es; fix that first')
    existing = [key for key, _ in specs if key in en]
    if existing:
        raise SystemExit('key(s) already present: %s' % ', '.join(existing))
    en_before = len([k for k in en if not k.startswith('@')])
    es_before = len([k for k in es if not k.startswith('@')])

    for key, value in specs:
        for language, field in (('en', 'en'), ('es', 'es')):
            if field not in value:
                raise SystemExit('%s: missing "%s"' % (key, field))
        declared = set(value.get('placeholders') or {})
        used = set(re.findall(r'\{(\w+)\}', value['en']))
        if declared != used:
            raise SystemExit('%s: placeholders %s != used %s'
                             % (key, sorted(declared), sorted(used)))
        for name, typ in (value.get('placeholders') or {}).items():
            if typ not in ('int', 'String', 'double'):
                raise SystemExit('%s: unsupported placeholder type %r' % (key, typ))

    append_to_arb(en_path, specs)
    append_to_arb(es_path, specs)

    block = '\n'.join(implementation(key, spec['en'], spec.get('placeholders')).rstrip('\n')
                      for key, spec in specs)
    signatures = ''.join('  ' + signature(key, spec.get('placeholders')) + '\n'
                         for key, spec in specs)
    insert_before_class_end(os.path.join(root, 'lib/l10n/app_localizations.dart'), signatures)
    insert_before_file_end(os.path.join(root, 'lib/l10n/app_localizations_en.dart'), block)
    insert_before_file_end(os.path.join(root, 'lib/l10n/app_localizations_es.dart'),
                           '\n'.join(implementation(key, spec['es'],
                                                     spec.get('placeholders')).rstrip('\n')
                                     for key, spec in specs))

    # ── verification ────────────────────────────────────────────────────────
    en_after = json.load(open(en_path, encoding='utf-8'))
    es_after = json.load(open(es_path, encoding='utf-8'))
    assert list(en_after) == list(es_after), 'ARB order diverged'
    en_keys = [k for k in en_after if not k.startswith('@')]
    es_keys = [k for k in es_after if not k.startswith('@')]
    assert len(en_keys) == en_before + len(specs), (len(en_keys), en_before)
    assert len(es_keys) == es_before + len(specs), (len(es_keys), es_before)
    for key, spec in specs:
        assert en_after[key] == spec['en'] and es_after[key] == spec['es'], key
        if spec.get('placeholders'):
            assert en_after['@' + key]['placeholders'].keys() == spec['placeholders'].keys()
    for generated, language in (('app_localizations.dart', None),
                                ('app_localizations_en.dart', 'en'),
                                ('app_localizations_es.dart', 'es')):
        text = open(os.path.join(root, 'lib/l10n', generated), encoding='utf-8').read()
        for key, spec in specs:
            if language is None:
                needle = signature(key, spec.get('placeholders'))
            elif spec.get('placeholders'):
                needle = 'String %s(' % key
            else:
                needle = 'String get %s =>' % key
            assert needle in text, (generated, key)

    print('Added %d key(s): %s' % (len(specs), ', '.join(k for k, _ in specs)))
    dartparse = os.path.join(root, 'scripts/checks/dartparse.js')
    if os.path.exists(dartparse):
        files = ['lib/l10n/app_localizations.dart', 'lib/l10n/app_localizations_en.dart',
                 'lib/l10n/app_localizations_es.dart']
        result = subprocess.run(['node', dartparse] + files, cwd=root,
                                capture_output=True, text=True)
        print(result.stdout.strip() or result.stderr.strip())
        if result.returncode != 0:
            raise SystemExit('generated files do not parse; inspect before continuing')
    return 0


if __name__ == '__main__':
    sys.exit(main())
