#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Static checks that reproduce the flutter-analyzer diagnostics this project
keeps hitting when localizing widgets:

  UNDEFINED-SCOPE  `l10n.foo` / `context.foo` used with no declaration in scope
                   (analyzer: undefined_identifier).
  CONST-INVOKE     `l10n.foo` / `X.of(context)` inside a `const` expression
                   (analyzer: const_eval_method_invocation / invalid_constant).
  UNUSED-LOCAL     `final l10n = ...` / `final colors = ...` never used
                   (analyzer: unused_local_variable).
  CONST-VAR        `const` expression that reads a local variable
                   (analyzer: invalid_constant).
  UNUSED-ELEMENT   private method that is never called
                   (analyzer: unused_element).
  UNUSED-IMPORT    app_localizations.dart imported but never used
                   (analyzer: unused_import).

Usage:  python3 scripts/checks/check_dart_scopes.py <root> [more roots...]
Exit code 1 when anything is reported.
"""

import os
import re
import sys

KEYWORDS_BEFORE_PAREN = {
    'if', 'for', 'while', 'switch', 'catch', 'assert', 'return', 'yield',
    'is', 'as', 'in', 'do', 'else', 'try', 'on',
}

IdStart = re.compile(r'[A-Za-z_$]')
IdChar = re.compile(r'[A-Za-z0-9_$]')


def strip_code(src):
    """Blank out comments and the literal parts of strings, keeping offsets and
    newlines.  Interpolation expressions ($x, ${...}) are kept so that simple
    name-usage analysis still sees the referenced identifiers."""
    out = list(src)
    n = len(src)
    i = 0

    def blank(a, b):
        for k in range(a, min(b, n)):
            if out[k] != '\n':
                out[k] = ' '

    while i < n:
        c = src[i]
        # raw string prefix
        raw = False
        j = i
        if c in 'rR' and i + 1 < n and src[i + 1] in '\'"':
            raw = True
            j = i + 1
            c = src[j]
        if c == '/' and i + 1 < n and src[i + 1] == '/':
            end = src.find('\n', i)
            end = n if end < 0 else end
            blank(i, end)
            i = end
            continue
        if c == '/' and i + 1 < n and src[i + 1] == '*':
            depth = 1
            k = i + 2
            while k < n and depth:
                if src[k] == '/' and k + 1 < n and src[k + 1] == '*':
                    depth += 1
                    k += 2
                    continue
                if src[k] == '*' and k + 1 < n and src[k + 1] == '/':
                    depth -= 1
                    k += 2
                    continue
                k += 1
            blank(i, k)
            i = k
            continue
        if c in '\'"':
            quote = c
            triple = src[j:j + 3] == quote * 3
            k = j + (3 if triple else 1)
            blank(j, k)
            while k < n:
                if not raw and src[k] == '\\':
                    blank(k, k + 2)
                    k += 2
                    continue
                if src[k] == '$':
                    if k + 1 < n and src[k + 1] == '{':
                        depth = 1
                        mpos = k + 2
                        while mpos < n and depth:
                            if src[mpos] == '{':
                                depth += 1
                            elif src[mpos] == '}':
                                depth -= 1
                                if depth == 0:
                                    break
                            mpos += 1
                        blank(k, k + 2)
                        blank(mpos, mpos + 1)
                        k = mpos + 1
                        continue
                    kk = k + 1
                    while kk < n and IdChar.match(src[kk]):
                        kk += 1
                    blank(k, kk)
                    k = kk
                    continue
                if triple:
                    if src[k:k + 3] == quote * 3:
                        blank(k, k + 3)
                        k += 3
                        break
                    blank(k, k + 1)
                    k += 1
                    continue
                if src[k] == quote or src[k] == '\n':
                    blank(k, k + 1)
                    k += 1
                    break
                blank(k, k + 1)
                k += 1
            i = k
            continue
        i += 1
    return ''.join(out)


def build(text):
    """Return (code, depth_before, enclosing_braces, braces)."""
    depth_before = [0] * (len(text) + 1)
    encl = [[] for _ in range(len(text) + 1)]
    stack = []
    d = 0
    for i, ch in enumerate(text):
        depth_before[i] = d
        encl[i] = list(stack)
        if ch == '{':
            stack.append(i)
            d += 1
        elif ch == '}':
            if stack:
                stack.pop()
            d = max(0, d - 1)
    depth_before[len(text)] = d
    encl[len(text)] = list(stack)
    return depth_before, encl


DECL_L10N = re.compile(
    r'(?<![A-Za-z0-9_$.])(?:'
    r'final\s+AppLocalizations\??\s+l10n|late\s+final\s+AppLocalizations\??\s+l10n|'
    r'AppLocalizations\??\s+l10n|final\s+l10n\s*=)')
DECL_CONTEXT = re.compile(
    r'(?<![A-Za-z0-9_$.])(?:'
    r'final\s+BuildContext\s+context|late\s+final\s+BuildContext\s+context|'
    r'BuildContext\s+context|final\s+context\s*=|var\s+context\s*=)')
BARE_L10N = re.compile(r'(?<![A-Za-z0-9_$.])l10n(?![A-Za-z0-9_])')
DART_KEYWORDS = {
    'true', 'false', 'null', 'this', 'super', 'required', 'const', 'final',
    'var', 'late', 'in', 'is', 'as', 'new', 'void', 'static', 'await',
    'async', 'sync', 'return', 'if', 'else', 'for', 'while', 'switch',
    'case', 'default', 'break', 'continue', 'try', 'catch', 'finally',
    'throw', 'rethrow', 'extends', 'implements', 'with', 'mixin', 'enum',
    'class', 'abstract', 'factory', 'operator', 'get', 'set', 'yield',
    'dynamic', 'assert', 'do', 'export', 'import', 'library', 'part', 'show',
    'hide', 'external', 'deferred', 'covariant', 'extension', 'on', 'typedef',
}

BARE_CONTEXT = re.compile(r'(?<![A-Za-z0-9_$.])context(?![A-Za-z0-9_])')
CLASS_RE = re.compile(r'(?m)^\s*(?:abstract\s+)?class\s+(\w+)[^{]*?\{')
STATE_RE = re.compile(r'extends\s+(?:[\w.]*\.)?State\s*<')


def build(code):
    """(depth_before, enclosing_braces, paren_match) for a stripped source."""
    n = len(code)
    depth_before = [0] * (n + 1)
    encl = [[] for _ in range(n + 1)]
    stack = []
    paren_stack = []
    paren_match = {}
    d = 0
    for i, ch in enumerate(code):
        depth_before[i] = d
        encl[i] = list(stack)
        if ch == '{':
            stack.append(i)
            d += 1
        elif ch == '}':
            if stack:
                stack.pop()
            d = max(0, d - 1)
        elif ch == '(':
            paren_stack.append(i)
        elif ch == ')':
            if paren_stack:
                paren_match[paren_stack.pop()] = i
    depth_before[n] = d
    encl[n] = list(stack)
    return depth_before, encl, paren_match


def class_regions(code):
    """[(body_open, body_close, is_state, name)] for every class body."""
    out = []
    for m in CLASS_RE.finditer(code):
        header = code[m.start():m.end()]
        open_idx = code.index('{', m.start())
        depth = 0
        close = len(code) - 1
        for k in range(open_idx, len(code)):
            if code[k] == '{':
                depth += 1
            elif code[k] == '}':
                depth -= 1
                if depth == 0:
                    close = k
                    break
        out.append((open_idx, close, bool(STATE_RE.search(header)), m.group(1)))
    return out


def statement_start(code, encl, pos, limit=4000):
    """Start of the statement containing pos.  Only separators that belong to
    the very same block chain count, so a statement never reaches back into a
    sibling function that happens to sit at the same brace depth."""
    mine = encl[pos]
    for k in range(pos - 1, max(-1, pos - limit), -1):
        ch = code[k]
        if ch == ';' and encl[k] == mine:
            return k + 1
        if ch in '{}' and len(encl[k]) < len(mine):
            return k + 1
    return max(0, pos - limit)


def block_end(code, open_idx):
    depth = 0
    for k in range(open_idx, len(code)):
        if code[k] == '{':
            depth += 1
        elif code[k] == '}':
            depth -= 1
            if depth == 0:
                return k
    return len(code)


def const_spans(code):
    """Yield (const_pos, span_start, span_end) for every `const` expression."""
    for m in re.finditer(r'(?<![A-Za-z0-9_$.])const(?![A-Za-z0-9_$])', code):
        k = m.end()
        while k < len(code) and code[k] in ' \t\n':
            k += 1
        if k >= len(code):
            continue
        if code[k] in '[{':
            closes = ']' if code[k] == '[' else '}'
            depth = 0
            end = None
            for j in range(k, len(code)):
                if code[j] == code[k]:
                    depth += 1
                elif code[j] == closes:
                    depth -= 1
                    if depth == 0:
                        end = j
                        break
            if end is None:
                continue
        else:
            nm = re.match(r'[\w.]+(<[^;{}]*>)?', code[k:])
            if not nm:
                continue
            p = k + nm.end()
            if p >= len(code) or code[p] != '(':
                continue  # `const Foo x = ...` declaration
            depth = 0
            end = None
            for j in range(p, len(code)):
                if code[j] == '(':
                    depth += 1
                elif code[j] == ')':
                    depth -= 1
                    if depth == 0:
                        end = j
                        break
            if end is None:
                continue
        yield m.start(), k, end


def check_file(path):
    src = open(path, encoding='utf-8', errors='replace').read()
    code = strip_code(src)
    _depth_before, encl, paren_match = build(code)
    classes = class_regions(code)
    problems = []

    def line_of(pos):
        return code.count('\n', 0, pos) + 1

    def snippet(pos):
        line = line_of(pos)
        lines = src.split('\n')
        return lines[line - 1].strip()[:90] if line <= len(lines) else ''

    def in_state_class(pos):
        for open_idx, close, is_state, _ in classes:
            if open_idx < pos < close and is_state:
                return True
        return False

    def is_param(pos):
        """True when the token at pos is a parameter of a function or lambda."""
        best = None
        for op, cp in paren_match.items():
            if op < pos < cp and (best is None or op > best):
                best = op
        if best is None:
            return False
        k = best - 1
        while k >= 0 and code[k] in ' \t\n':
            k -= 1
        word = re.match(r'[A-Za-z_]+$', code[:k + 1])
        if word and word.group(0) in KEYWORDS_BEFORE_PAREN:
            return False
        close = paren_match[best]
        j = close + 1
        while j < len(code) and code[j] in ' \t\n':
            j += 1
        tail = code[j:j + 12]
        for kw in ('async', 'sync'):
            if tail.startswith(kw):
                j += len(kw)
                while j < len(code) and code[j] in ' \t\n*':
                    j += 1
                tail = code[j:j + 12]
        return tail.startswith('{') or tail.startswith('=>')

    def is_decl(pos, kind):
        word = 'l10n' if kind == 'l10n' else 'context'
        m = re.match(r'[A-Za-z0-9_]*', code[pos:])
        if code[pos:pos + len(word)] != word:
            return False
        if m and len(m.group(0)) != len(word):
            return False
        if is_param(pos):
            return True
        before = code[max(0, pos - 120):pos]
        if re.search(r'(?:final|late\s+final|var|AppLocalizations\??|BuildContext)\s+$', before):
            return True
        # typed local/field such as `Map<String, String> l10n` or `final l10n =`
        return bool(re.search(r'[A-Za-z_][\w<>,.? ]*\s+$', before)
                    and re.search(r'(?:^|[;{(,])\s*[A-Za-z_][\w<>,.? ]*\s+$', before))

    def declaration_positions(kind):
        pattern = BARE_L10N if kind == 'l10n' else BARE_CONTEXT
        return [m.start() for m in pattern.finditer(code) if is_decl(m.start(), kind)]

    decls = {'l10n': declaration_positions('l10n'), 'context': declaration_positions('context')}

    def params_of_block(b, kind):
        """Parameter declarations belonging to the body that starts at b."""
        out = []
        for d in decls[kind]:
            if d >= b:
                continue
            op = None
            for o, cp in paren_match.items():
                if o < d < cp and (op is None or o > op):
                    op = o
            if op is None or paren_match[op] >= b:
                continue
            j = paren_match[op] + 1
            while j < len(code) and code[j] in ' \t\n':
                j += 1
            tail = code[j:j + 12]
            for kw in ('async', 'sync'):
                if tail.startswith(kw):
                    j += len(kw)
                    while j < len(code) and code[j] in ' \t\n*':
                        j += 1
                    tail = code[j:j + 12]
            if tail.startswith('=>'):
                k = j + 2
                while k < len(code) and code[k] in ' \t\n':
                    k += 1
                if k < len(code) and code[k] == '{' and k == b:
                    out.append(d)
                continue
            if j == b or tail.startswith('{') and j >= b - 2:
                out.append(d)
        return out

    def arrow_param_in_scope(pos, kind):
        """`builder: (context) => ...` puts the parameter in scope for the body.

        `params_of_block` only recognises `\u2026 => {\u2026}` and block bodies,
        so an expression body (the most common shape for builders) looked like a
        use with no declaration: a false positive.
        """
        for d in decls[kind]:
            if d >= pos:
                continue
            op = None
            for o, cp in paren_match.items():
                if o < d < cp and (op is None or o > op):
                    op = o
            if op is None:
                continue
            close = paren_match[op]
            if close >= pos:
                continue
            j = close + 1
            while j < len(code) and code[j] in ' \t\n':
                j += 1
            if code[j:j + 2] != '=>':
                continue
            # The body of the arrow function ends with the call that contains
            # the parameter list.
            outer = None
            for o, cp in paren_match.items():
                if o < op < cp and (outer is None or o > outer):
                    outer = o
            limit = paren_match[outer] if outer is not None else len(code)
            if pos < limit:
                return True
        return False

    def declared(pos, kind):
        if kind == 'context' and in_state_class(pos):
            return True
        if arrow_param_in_scope(pos, kind):
            return True
        ladders = list(reversed(encl[pos]))
        for b in ladders:
            for d in decls[kind]:
                if b < d < pos and (not encl[d] or encl[d][-1] == b) and not is_param(d):
                    return True
            if any(d < pos for d in params_of_block(b, kind)):
                return True
        for open_idx, close, _is_state, _name in classes:
            if open_idx < pos < close:
                for d in decls[kind]:
                    if (open_idx < d < pos and (not encl[d] or encl[d][-1] == open_idx)
                            and not is_param(d)):
                        return True
        # arrow functions / expression bodies and top level declarations
        start = statement_start(code, encl, pos)
        for d in decls[kind]:
            if start <= d < pos:
                return True
        return False

    for m in BARE_L10N.finditer(code):
        if is_decl(m.start(), 'l10n'):
            continue
        if not declared(m.start(), 'l10n'):
            problems.append(('UNDEFINED-SCOPE l10n', line_of(m.start()), snippet(m.start())))
    for m in BARE_CONTEXT.finditer(code):
        if is_decl(m.start(), 'context'):
            continue
        if re.match(r'\s*:', code[m.end():m.end() + 3]):
            continue  # named argument / label, not a reference
        if not declared(m.start(), 'context'):
            problems.append(('UNDEFINED-SCOPE context', line_of(m.start()), snippet(m.start())))

    # const expressions invoking methods
    for const_pos, span_start, span_end in const_spans(code):
        span = code[span_start:span_end + 1]
        if (re.search(r'(?<![A-Za-z0-9_$.])l10n\s*\.', span)
                or re.search(r'\.of\s*\(', span)):
            problems.append(('CONST-INVOKE', line_of(const_pos), snippet(const_pos)))

    # `const` expressions that reference a local variable
    declared_names = set()
    for m in re.finditer(r'(?<![A-Za-z0-9_$.])(?:final|late\s+final|var)\s+(?:[\w<>.?]+\s+)?(\w+)\s*=', code):
        declared_names.add(m.group(1))
    for op, cp in paren_match.items():
        j = cp + 1
        while j < len(code) and code[j] in ' \t\n':
            j += 1
        tail = code[j:j + 12]
        for kw in ('async', 'sync'):
            if tail.startswith(kw):
                j += len(kw)
                while j < len(code) and code[j] in ' \t\n*':
                    j += 1
                tail = code[j:j + 12]
        if not (tail.startswith('{') or tail.startswith('=>')):
            continue
        inner = code[op + 1:cp]
        for pm in re.finditer(r'(?<![A-Za-z0-9_$.])([a-z_]\w*)\s*(?=[,)]|$)', inner):
            name = pm.group(1)
            if name in ('true', 'false', 'null', 'this', 'super', 'required',
                        'const', 'final', 'var', 'in', 'is', 'as'):
                continue
            if inner[:pm.start(1)].rstrip().endswith(('=', ':', '.')):
                continue  # default value or named-argument value, not a parameter
            declared_names.add(name)
    for const_pos, span_start, span_end in const_spans(code):
        span = code[span_start:span_end + 1]
        for token in re.finditer(r'(?<![A-Za-z0-9_$.])([a-z_]\w*)', span):
            name = token.group(1)
            if name in DART_KEYWORDS:
                continue
            after = span[token.end():token.end() + 2].lstrip()
            if after.startswith((':', '(', '.', '=')):
                continue
            if name in declared_names:
                pos = span_start + token.start()
                problems.append(('CONST-VAR %s' % name, line_of(pos), snippet(pos)))
                break

    # unused private methods / getters (analyzer: unused_element)
    for m in re.finditer(r'(?m)^\s{0,4}(?:static\s+)?[\w<>,.?\s]+?\s(_[A-Za-z]\w*)\s*\(',
                         code):
        name = m.group(1)
        if name.startswith('__'):
            continue
        rest = code[:m.start()] + code[m.end():]
        # Spread elements (`..._privateMethod()`) are calls, but the dot before
        # the name made the reference look like a member access.
        rest = rest.replace('...', '   ')
        if not re.search(r'(?<![A-Za-z0-9_$.])%s(?![A-Za-z0-9_])' % re.escape(name), rest):
            problems.append(('UNUSED-ELEMENT %s' % name, line_of(m.start()), snippet(m.start())))

    # an app_localizations import that the file never uses
    if re.search(r"import\s+['\"][^'\"]*app_localizations\.dart['\"]", src):
        if not re.search(r'\bAppLocalizations\b|lookupAppLocalizations\s*\(', code):
            problems.append(('UNUSED-IMPORT app_localizations', 1, 'unused import'))

    # declared but unused locals
    for m in re.finditer(r'(?<![A-Za-z0-9_$.])(?:final|late\s+final)\s+'
                         r'(?:[\w<>.?]+\s+)?(l10n|colors)\s*=', code):
        name = m.group(1)
        if not encl[m.start()]:
            continue
        brace = encl[m.start()][-1]
        close = block_end(code, brace)
        rest = code[m.end():close]
        rest = rest.replace('...', '   ')
        if not re.search(r'(?<![A-Za-z0-9_$.])%s(?![A-Za-z0-9_])' % re.escape(name), rest):
            problems.append(('UNUSED-LOCAL %s' % name, line_of(m.start()), snippet(m.start())))

    return problems


def main():
    roots = sys.argv[1:] or ['lib', 'test']
    files = []
    for root in roots:
        if os.path.isdir(root):
            for dirpath, _dirnames, filenames in os.walk(root):
                if '/l10n/' in dirpath + '/':
                    continue
                for fn in filenames:
                    if fn.endswith('.dart'):
                        files.append(os.path.join(dirpath, fn))
        elif root.endswith('.dart'):
            files.append(root)
    total = 0
    for path in sorted(files):
        problems = check_file(path)
        for kind, line, text in problems:
            print('%s %s:%d  %s' % (kind, path, line, text))
            total += 1
    print('\n%d issue(s) in %d file(s).' % (total, len(files)))
    return 1 if total else 0


if __name__ == '__main__':
    sys.exit(main())
