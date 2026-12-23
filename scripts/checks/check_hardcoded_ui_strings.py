#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Find user-visible text that never went through the ARB files.

Three rounds of localization work kept leaving literals behind: the passes
looked for `AppLocalizations` references, so a hardcoded "3 seleccionado(s)",
"Dólar USD" or "PIN incorrecto" was invisible to them. This check looks at the
string literals that end up on screen instead.

Heuristic: a literal passed to a UI slot (`Text(`, `label:`, `title:`,
`subtitle:`, `hintText:`, `tooltip:`, `semanticLabel:`, `message:`...) that
contains a Spanish word from the list below or a Spanish-only character
(áéíóúñ¿¡). Those literals must come from `AppLocalizations`.

Deliberately left alone (see ALLOW): endonyms in the language picker, brand
names, symbols, numbers, date patterns and emoji. A literal that only
interpolates (`Text('${l10n.total}')`) matches nothing because it has no text
of its own; but one that mixes a console with fixed words does, wherever they
sit, including inside the braces:

    Text('${n} ${n == 1 ? 'entrada' : 'entradas'}')

A string regex pairs those quotes wrong and misses the plural (it shipped as
"entradas" in the English build), so `Text(` slots are walked whole with a
small state machine that knows about interpolation, escapes and triple quotes.

Usage:  python3 check_hardcoded_ui_strings.py <root> [more roots...]
        python3 check_hardcoded_ui_strings.py --selftest
        python3 check_hardcoded_ui_strings.py --vocabulary <root>
"""
import os
import re
import sys

UI_SLOT = re.compile(
    r"""(?:Text\(|label:|title:|subtitle:|hintText:|tooltip:|labelText:|"""
    r"""helperText:|semanticLabel:|message:|text:|content:|hint:|labelText)"""
    r"""\s*(['"])((?:[^'"\\]|\\.)*?)\1"""
)

# A helper that returns a translated string (`String _unitLabel() => 'dias'`) is
# user-visible too, but no slot sees it.
RETURNED = re.compile(r"""\breturn\s+(['"])((?:[^'"\\]|\\.)*?)\1""")

# Stems of Spanish words that show up in this UI. Kept short on purpose: every
# entry is a word that is wrong (or untranslated) in the English build.
SPANISH = re.compile(
    r'(?i)\b(?:'
    r'fijad|estimad|cerrad|abiert|pendient|completad|seleccionad|ocurrenci|'
    r'tarea|nota|proyecto|objetivo|etiqueta|diario|cuaderno|viaje|libro|'
    r'medic|festiv|recordator|ingreso|gasto|presupuest|moneda|'
    r'd[ií]a|hora|minuto|veces|mes|a[nñ]o|semana|plantilla|estado|formato|'
    r'portada|foto|limpiar|fecha|guardar|crear|editar|borrar|eliminar|entrad|'
    r'elemento|a[nñ]adir|buscar|cargar|vac[ií]|ning[uú]n|todav[ií]a|siempre|nunca|'
    r'desde|hasta|cantidad|resumen|ajuste|incorrect|reciente|restaurar'
    r')(?:(?:o|a)s?|s|es)?\b'
)
SPANISH_CHARS = re.compile(r'[áéíóúñ¿¡]', re.IGNORECASE)
# A literal that only interpolates (`'$count'`, `'${x}'`) has no text of its own.
ONLY_INTERPOLATION = re.compile(r'^\s*(?:\$[\w.]+|\$\{[^}]*\}|\s)+\s*$')


def is_identifier(text):
    """True for keys, ids, routes and camelCase/snake_case names, not text."""
    if ' ' in text:
        return False
    if any(mark in text for mark in ('_', '.', '/', ':')):
        return True
    return bool(re.match(r'^[A-Za-z]*[a-z][A-Z]', text))

# Literals that are intentionally not translated, with the reason.
ALLOW = [
    (re.compile(r'^Espa[nñ]ol$'), 'language picker endonym'),
    (re.compile(r'^English$'), 'language picker endonym'),
    (re.compile(r'^(Outlook|Gmail)$'), 'brand name'),
    (re.compile(r'^\W*$'), 'symbols, numbers, emoji only'),
]


def strip_comments(src):
    """Blank comments (keeping line structure) so docs do not raise findings."""
    out = list(src)
    i, n = 0, len(src)
    while i < n:
        c = src[i]
        if c == '/' and i + 1 < n and src[i + 1] == '/':
            while i < n and src[i] != '\n':
                out[i] = ' '
                i += 1
        elif c == '/' and i + 1 < n and src[i + 1] == '*':
            while i < n and not (src[i] == '*' and i + 1 < n and src[i + 1] == '/'):
                if src[i] != '\n':
                    out[i] = ' '
                i += 1
            i = min(i + 2, n)
        else:
            i += 1
    return ''.join(out)


def scan(window, start=0):
    """Walk Dart source and yield `('code', index)` / `('literal', text)`.

    A regex cannot tell where a string starts and ends here: in
    `'${n == 1 ? 'uno' : 'varios'}'` the quote that opens the nested literal
    looks like it closes the outer one, so every later match is off by one. The
    walk keeps a stack instead — code, literal, `${` pushes code again, `}`
    returns to the literal — and only reports characters that are real code.
    """
    stack = [['code', None, 0]]
    i, n = start, len(window)
    while i < n:
        frame = stack[-1]
        ch = window[i]
        if frame[0] == 'string3':
            if ch == frame[1] and window[i:i + 3] == ch * 3:
                stack.pop()
                yield ('literal', ''.join(frame[2]))
                i += 3
                continue
            if ch == '\\':
                frame[2].append(window[i:i + 2])
                i += 2
                continue
            frame[2].append(ch)
            i += 1
            continue
        if frame[0] == 'string':
            if ch == '\\':
                frame[2].append(window[i:i + 2])
                i += 2
                continue
            if ch == frame[1]:
                stack.pop()
                yield ('literal', ''.join(frame[2]))
                i += 1
                continue
            if ch == '$' and i + 1 < n and window[i + 1] == '{':
                stack.append(['code', None, 0])
                i += 2
                continue
            frame[2].append(ch)
            i += 1
            continue
        # code
        if ch in "'\"":
            if window[i:i + 3] == ch * 3:
                stack.append(['string3', ch, []])
                i += 3
            else:
                stack.append(['string', ch, []])
                i += 1
            continue
        if ch == '{':
            frame[2] += 1
        elif ch == '}':
            if len(stack) > 1 and frame[2] == 0:
                stack.pop()
            else:
                frame[2] = max(0, frame[2] - 1)
        else:
            yield ('code', i)
        i += 1


def string_literals(window):
    """Every complete string literal in `window`, interpolations included."""
    return [value for kind, value in scan(window) if kind == 'literal']


def match_paren(src, open_index):
    """Index of the `)` that closes the `(` at `open_index`, or -1."""
    depth = 0
    for kind, index in scan(src, open_index):
        if kind != 'code':
            continue
        ch = src[index]
        if ch == '(':
            depth += 1
        elif ch == ')':
            depth -= 1
            if depth == 0:
                return index
    return -1


def is_suspicious(text):
    """True when `text` would reach the screen untranslated."""
    if not text.strip() or 'l10n.' in text or '.of(context)' in text:
        return False
    if ONLY_INTERPOLATION.match(text) or is_identifier(text):
        return False
    if not (SPANISH.search(text) or SPANISH_CHARS.search(text)):
        return False
    if any(pattern.match(text) for pattern, _ in ALLOW):
        return False
    return True


def nested_literals(src, slot_start, slot_end):
    """Spanish literals nested inside a UI argument (`'${a} ${b ? 'x' : 'y'}'`)."""
    found = []
    for text in string_literals(src[slot_start:slot_end]):
        # The outer literal is reported by the caller, interpolation and all;
        # a literal that still carries `$` is that same console, not a word.
        if '$' in text or not is_suspicious(text):
            continue
        found.append(text)
    return found



def log_line(line):
    return any(marker in line for marker in
               ('debugPrint', 'Logger', 'logger.', 'log(', 'LogInterceptor'))


def find_in(src, returned_is_seed=False):
    """Yield (line_number, text) for every suspicious UI literal in `src`.

    Matched over the whole file, not per line: most of the calls in this code
    base put the literal on the line after `Text(`, and a line-based scan
    silently misses those.
    """
    src = strip_comments(src)
    matches = list(UI_SLOT.finditer(src))
    # `lib/models/` holds the seed values of user editable data (default event
    # types, tags, finance categories). They are stored as written and shown
    # through a display-layer mapping, so a Spanish literal there is expected.
    if not returned_is_seed:
        matches += list(RETURNED.finditer(src))
    for match in sorted(matches, key=lambda m: m.start()):
        start = match.start()
        number = src.count('\n', 0, start) + 1
        line_start = src.rfind('\n', 0, start) + 1
        line_end = src.find('\n', start)
        line = src[line_start:line_end if line_end != -1 else len(src)]
        if log_line(line):
            continue
        text = match.group(2)
        if is_suspicious(text):
            yield number, text
            continue
        # The literal that reaches the screen may be only the console of an
        # interpolation (`'${a} ${b ? 'x' : 'y'}'`, or a triple-quoted block);
        # then the words live inside the slot and a string regex never sees
        # them paired correctly, so the whole argument is walked.
        if 'Text(' not in match.group(0):
            continue
        open_index = src.find('(', match.start())
        close_index = match_paren(src, open_index) if open_index != -1 else -1
        if close_index == -1:
            continue
        for nested in nested_literals(src, open_index, close_index):
            yield number, nested


def iterate(roots):
    for root in roots:
        for folder, _, files in os.walk(root):
            if os.sep + 'l10n' in folder:
                continue
            for name in sorted(files):
                if name.endswith('.dart') and not name.startswith('app_localizations'):
                    yield os.path.join(folder, name)


SELFTEST = [
    # (snippet, expected findings)
    ("Text('3 seleccionado(s)'),", 1),
    ("subtitle: '$count fijadas',", 1),
    ("Text('Nueva nota'),", 1),
    ("Text('PIN incorrecto'),", 1),
    ("Text(l10n.createTask),", 0),
    ("subtitle: '$pinnedNotes ${l10n.pinned}',", 0),
    ("Text('Portada'),", 1),
    ("// Text('Nueva nota') comentado", 0),
    ("Text('Outlook'),", 0),
    ("Text(\n  'ocurrencias',\n),", 1),      # literal on the next line
    ("Text('RECIENTES'),", 1),                # uppercase Spanish
    ("title: Text(\n  'Portada',\n),", 1),
    ("return 'dias';", 1),                    # returned from a helper
    ("return 'cat_expense_other';", 0),
    ("return 'diary';", 0),
    ("return 'Message';", 0),
    ("hintText: '0',", 0),
    ("Text('New note'),", 0),
    # Words hidden inside the interpolation of a UI slot.
    ("Text('${n} ${n == 1 ? 'entrada' : 'entradas'}'),", 2),
    ("Text('${n} ${n == 1 ? 'elemento' : 'elementos'}'),", 2),
    ("Text('${l10n.total} ${l10n.items}'),", 0),
    # The scanner is not a regex: an escaped quote and a triple-quoted literal
    # must not desync it (a desync shows up as a false positive everywhere).
    ("Text('It\\'s ${n} dias'),", 1),
    ("Text('''\n  nueva nota\n'''),", 1),
]


def vocabulary(roots):
    """Print every word left in a clean UI slot, with one location each.

    The Spanish list only knows the words it was taught. Reading the whole
    vocabulary of the slots is how the next one is found: a duplicated title
    suffix (`(copia)`), a label that happens to read the same in both
    languages (`Color`, `total`), or a brand name that is fine where it is.
    Interpolations are removed first, so `'${p.title} (copia)'` reports
    `copia` and not `title`.
    """
    seen = {}
    for path in iterate(roots):
        with open(path, encoding='utf-8', errors='replace') as handle:
            src = strip_comments(handle.read())
        for match in UI_SLOT.finditer(src):
            text = match.group(2)
            if is_suspicious(text):
                continue
            plain = re.sub(r'\$\{[^}]*\}', ' ', text)
            plain = re.sub(r'\$\w+', ' ', plain)
            for word in re.findall(r'[A-Za-zÁÉÍÓÚÑáéíóúñ]{2,}', plain):
                seen.setdefault(word, '%s:%d' % (
                    path, src.count('\n', 0, match.start()) + 1))
    for word in sorted(seen, key=str.lower):
        print('%-28s %s' % (word, seen[word]))
    print('\n%d distinct word(s) in clean UI slots.' % len(seen))
    return 0


def selftest():
    failures = []
    for snippet, expected in SELFTEST:
        got = len(list(find_in(snippet)))
        if got != expected:
            failures.append('%-45s expected %d, got %d' % (snippet, expected, got))
    return failures


def main():
    # Finding text can contain an emoji; a Windows cp1252 console would fail
    # with UnicodeEncodeError before reporting the actual literal.
    if hasattr(sys.stdout, 'reconfigure'):
        sys.stdout.reconfigure(encoding='utf-8')
    if '--selftest' in sys.argv:
        failures = selftest()
        print('\n'.join(failures) if failures
              else 'selftest: %d/%d snippets classified correctly.'
                   % (len(SELFTEST), len(SELFTEST)))
        return 1 if failures else 0

    if '--vocabulary' in sys.argv:
        roots = [a for a in sys.argv[1:] if a != '--vocabulary'] or ['.']
        return vocabulary(roots)

    roots = sys.argv[1:] or ['.']
    findings = 0
    checked = 0
    for path in iterate(roots):
        checked += 1
        with open(path, encoding='utf-8', errors='replace') as handle:
            for number, text in find_in(
                handle.read(),
                returned_is_seed='/models/' in path.replace(os.sep, '/')):
                print('HARDCODED-TEXT %s:%d  %r' % (path, number, text))
                findings += 1
    print('\n%d file(s) checked; %d untranslated UI literal(s).' % (checked, findings))
    return 1 if findings else 0


if __name__ == '__main__':
    sys.exit(main())
