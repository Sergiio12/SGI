#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Measure the text palette against WCAG AA, and keep it in one place.

Two failure modes this exists for, both invisible in a screenshot taken on a
good monitor by a good pair of eyes:

  * `textTertiary` was `#A1A1AA` on light surfaces (2.33-2.56:1) and `#71717A`
    on dark ones (3.51-4.12:1). It paints input hints, captions and the
    unselected bottom-navigation labels, all between 9 and 14 px, so AA asks
    for 4.5:1 and none of them reached it.
  * `onAccent` used a fixed `computeLuminance() > 0.52` threshold, which gave
    white labels to nine of the twelve offered accents at 1.98-3.76:1. The
    crossover where black and white score the same is 0.1791.

The palette lives in `lib/config/design/app_colors.dart`; `lib/config/theme.dart`
used to repeat the text hex values. The checker reads the values from the
palette, recomputes the contrast ratios, and refuses a literal text colour in
`theme.dart` so the two cannot drift apart again.

The accent is a *fill*: it is chosen to look good under a label. Measured as
text it lands between 1.80:1 and 4.27:1 on the light surfaces and between
2.71:1 and 4.38:1 on the dark ones, so a label painted with `colors.accent`
fails AA for all twelve offered accents. `BrainColors.accentText` is the same
hue moved towards white or black until it reaches 4.6:1 on the worst surface of
the theme, and the same rule is enforced here in both directions: the derived
colour must pass for every offered accent, and the tree must not paint text
with `colors.accent` again.

Only the base surfaces are measured (scaffold, surface, card, elevated card).
Text painted on an accent fill or on a translucent overlay has a different
background per call site and is not decidable from this file.

Usage:  python3 scripts/checks/check_contrast.py
        python3 scripts/checks/check_contrast.py --selftest
"""
import math
import os
import re
import sys

PALETTE = 'lib/config/design/app_colors.dart'
THEME = 'lib/config/theme.dart'
SUBTREE = 'lib'

AA_NORMAL = 4.5
TEXT_KEYS = ('textPrimary', 'textSecondary', 'textTertiary')
BACKGROUND_KEYS = ('scaffoldBackground', 'surface', 'card', 'cardElevated')
CROSSOVER = 0.1791  # L where 1.05/(L+0.05) == (L+0.05)/0.05

COLOR_ENTRY = re.compile(r'\b(\w+)\s*:\s*(?:const\s+)?Color\(0x([0-9A-Fa-f]{8})\)')
FACTORY = re.compile(r'factory\s+BrainColors\.(light|dark)\s*\(')
THRESHOLD = re.compile(r'computeLuminance\(\)\s*>\s*([0-9.]+)')


def luminance(rgb):
    def channel(value):
        c = value / 255
        return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4
    r, g, b = (rgb >> 16) & 0xFF, (rgb >> 8) & 0xFF, rgb & 0xFF
    return 0.2126 * channel(r) + 0.7152 * channel(g) + 0.0722 * channel(b)


def ratio(a, b):
    la, lb = luminance(a), luminance(b)
    hi, lo = max(la, lb), min(la, lb)
    return (hi + 0.05) / (lo + 0.05)


def balanced(src, open_idx):
    pairs = {'(': ')', '[': ']', '{': '}'}
    depth = 0
    for i in range(open_idx, len(src)):
        c = src[i]
        if c in pairs:
            depth += 1
        elif c in ')]}':
            depth -= 1
            if depth == 0:
                return src[open_idx + 1:i]
    return src[open_idx + 1:]


def factories(src):
    """{name: {key: 0xRRGGBB}} for the light and dark constructors."""
    out = {}
    for m in FACTORY.finditer(src):
        params = balanced(src, m.end() - 1)
        # Skip the `{...}` parameter list (named args) to reach the body.
        cursor = m.end() + len(params) + 1
        brace = src.find('{', cursor)
        if brace < 0:
            continue
        body = balanced(src, brace)
        values = {}
        for entry in COLOR_ENTRY.finditer(body):
            # Alpha is dropped on purpose: these tokens are painted over the
            # theme's own surfaces, and half-transparent fills are not text.
            values.setdefault(entry.group(1), int(entry.group(2), 16) & 0xFFFFFF)
        out[m.group(1)] = values
    return out


def analyse_palette(src):
    problems = []
    themes = factories(src)
    if set(themes) != {'light', 'dark'}:
        return [f'expected a light and a dark factory, found {sorted(themes)}']
    for name, values in themes.items():
        for fg_key in TEXT_KEYS:
            fg = values.get(fg_key)
            if fg is None:
                problems.append(f'{name}: no opaque {fg_key}')
                continue
            for bg_key in BACKGROUND_KEYS:
                bg = values.get(bg_key)
                if bg is None:
                    continue
                r = ratio(fg, bg)
                if r < AA_NORMAL:
                    problems.append(
                        f'{name}: {fg_key} #{fg:06X} on {bg_key} #{bg:06X} '
                        f'is {r:.2f}:1, below AA {AA_NORMAL}')

    # onAccent: the helper must sit on the black/white crossover.
    th = THRESHOLD.search(src)
    if not th:
        problems.append('no `computeLuminance() > …` threshold for onAccent')
    else:
        value = float(th.group(1))
        black = (value + 0.05) / 0.05
        white = 1.05 / (value + 0.05)
        worst = min(black, white)
        if abs(value - CROSSOVER) > 0.002:
            problems.append(
                f'onAccent threshold {value} is not the black/white crossover '
                f'{CROSSOVER}: the worse of the two is {worst:.2f}:1')
        elif worst < AA_NORMAL:
            problems.append(f'onAccent guarantees only {worst:.2f}:1')
    if src.count('onAccent: _readableOn(accent)') != 2:
        problems.append('onAccent is not derived from _readableOn() in both '
                        'factories')
    return problems


def analyse_theme(src):
    problems = []
    literal = re.compile(r'\b(textPrimary|textSecondary|textTertiary)\s*:\s*'
                         r'(?:const\s+)?Color\(0x')
    for m in literal.finditer(src):
        problems.append(f'{m.group(1)} is a literal colour again; take it from '
                        f'BrainColors instead')
    return problems


OFFERED = re.compile(r'offeredAccents\s*=\s*\[(.*?)\]', re.S)
BG_CONST = re.compile(r'static\s+const\s+Color\s+(\w+)\s*=\s*'
                      r'Color\(0x([0-9A-Fa-f]{8})\)')
ACCENT_FIELD = re.compile(r'accentText:\s*_accentTextOn\(accent,\s*(\w+)\)')
TARGET = re.compile(r'const\s+target\s*=\s*([0-9.]+)')
HELPER = re.compile(r'static\s+Color\s+_accentTextOn\s*\([^)]*\)\s*\{(.*?)\n  \}',
                    re.S)

# Shapes that paint text (not a fill) with the accent.
# The colour may sit in a ternary branch (flag ? colors.accent : text),
# which used to slip past a pattern anchored to color: colors.accent.
_TERNARY = r'(?:[^,;\n()]*\?\s*)?'
TEXT_PROPERTY = re.compile(r'\b(?:labelColor|selectedItemColor|foregroundColor|'
                           r'iconColor):\s*' + _TERNARY +
                           r'colors\.accent(?=\s*[,):])')
TEXT_STYLE = re.compile(r'\bTextStyle\s*\(')
PLAIN_ACCENT = re.compile(r'(?<![\w.])color:\s*' + _TERNARY +
                          r'colors\.accent(?=\s*[,):])')

# Semantic colours (red/green/...) are fills and icons. As text on a theme
# surface they measure 2.2-3.8:1 in the light theme, below AA; they may keep
# painting text only over a known dark/coloured fill, which this narrow gate
# cannot see, so the codebase keeps that count at zero.
SEMANTIC_COLOR = re.compile(
    r'(?<![\w.])color:\s*' + _TERNARY + r'colors\.'
    r'(?:red|green|orange|blue|purple|yellow|cyan|pink)(?=\s*[,):])')
SEMANTIC_TEXT_PROPERTY = re.compile(
    r'\b(?:labelColor|selectedItemColor|foregroundColor|textColor):\s*' +
    _TERNARY +
    r'colors\.(?:red|green|orange|blue|purple|yellow|cyan|pink)(?=\s*[,):])')


def mask(src):
    """Blank out comments and string contents, keeping every offset."""
    out = list(src)
    i, n = 0, len(src)
    while i < n:
        c = src[i]
        if c == '/' and i + 1 < n and src[i + 1] == '/':
            while i < n and src[i] != '\n':
                out[i] = ' '
                i += 1
            continue
        if c == '/' and i + 1 < n and src[i + 1] == '*':
            out[i] = ' '
            if i + 1 < n:
                out[i + 1] = ' '
            i += 2
            while i < n and not src.startswith('*/', i):
                if src[i] != '\n':
                    out[i] = ' '
                i += 1
            if i < n:
                out[i] = ' '
                if i + 1 < n:
                    out[i + 1] = ' '
                i += 2
            continue
        if c in '"\'':
            quote = src[i:i + 3] if src[i:i + 3] in ("'''", '"""') else c
            for k in range(len(quote)):
                if i + k < n:
                    out[i + k] = ' '
            i += len(quote)
            while i < n and not src.startswith(quote, i):
                if src[i] != '\n':
                    out[i] = ' '
                i += 1
            for k in range(len(quote)):
                if i + k < n:
                    out[i + k] = ' '
            i += len(quote)
            continue
        i += 1
    return ''.join(out)


def close_of(masked, idx):
    """Index of the bracket closing the one at `idx`."""
    depth = 0
    for i in range(idx, len(masked)):
        if masked[i] in '([{':
            depth += 1
        elif masked[i] in ')]}':
            depth -= 1
            if depth == 0:
                return i
    return len(masked) - 1


def move_towards(rgb, destination, t):
    """What `Color.lerp` does for two opaque colours: per-channel linear mix."""
    return tuple(round(c + (d - c) * t) for c, d in zip(rgb, destination))


def accent_text(fill, background, target):
    """Mirror of `BrainColors._accentTextOn`."""
    if ratio(fill, background) >= target:
        return fill
    goes_white = luminance(background) < 0.5
    destination = (255, 255, 255) if goes_white else (0, 0, 0)
    start = ((fill >> 16) & 0xFF, (fill >> 8) & 0xFF, fill & 0xFF)
    for step in range(1, 101):
        candidate = move_towards(start, destination, step / 100)
        packed = (candidate[0] << 16) | (candidate[1] << 8) | candidate[2]
        if ratio(packed, background) >= target:
            return packed
    return (destination[0] << 16) | (destination[1] << 8) | destination[2]


def analyse_accent_text(src):
    """Every offered accent must keep a readable label in both themes.

    The numbers come from a mirror of `_accentTextOn` (same target, same 1%
    steps towards white or black). A mirror is only worth something while it
    still describes the Dart code, so the helper's body is checked for the
    shape it assumes; a hand-written list of twelve forced colours is not.
    """
    problems = []
    offered = OFFERED.search(src)
    if not offered:
        return ['no offeredAccents list in the palette']
    accents = [int(v, 16) & 0xFFFFFF
               for v in re.findall(r'Color\(0x([0-9A-Fa-f]{8})\)',
                                   offered.group(1))]
    if len(accents) < 2:
        return [f'offeredAccents has {len(accents)} colour(s)']

    call_sites = ACCENT_FIELD.findall(src)
    if len(call_sites) != 2:
        return ['accentText is not derived from a background in both factories']
    if len(set(call_sites)) != 2:
        problems.append('both factories derive accentText from the same '
                        'background')

    helper = HELPER.search(src)
    if not helper:
        return problems + ['no _accentTextOn in the palette']
    body = helper.group(1)
    for token, why in (('Color.lerp(', 'it does not interpolate'),
                       ('_contrast(', 'it does not measure'),
                       ('step', 'it does not walk towards white/black')):
        if token not in body:
            problems.append(f'_accentTextOn no longer matches the mirror in '
                            f'this checker: {why}')

    target_match = TARGET.search(body)
    target = float(target_match.group(1)) if target_match else AA_NORMAL
    if target < AA_NORMAL:
        problems.append(f'derivation target {target} is below AA {AA_NORMAL}')

    constants = {m.group(1): int(m.group(2), 16) & 0xFFFFFF
                 for m in BG_CONST.finditer(src)}
    for theme in call_sites:
        background = constants.get(theme)
        if background is None:
            problems.append(f'{theme} is not a constant Color in the palette')
            continue
        for accent in accents:
            text = accent_text(accent, background, target)
            got = ratio(text, background)
            if got < AA_NORMAL:
                problems.append(
                    f'accent #{accent:06X}: accentText #{text:06X} on '
                    f'{theme} #{background:06X} is {got:.2f}:1, below AA')
    return problems


def analyse_accent_usage(roots):
    """`colors.accent` may fill, but it may not paint text."""
    problems = []
    for path in dart_files(roots):
        with open(path, encoding='utf-8') as fh:
            src = fh.read()
        for line in semantic_text_lines(src):
            problems.append(f'{path}:{line}: text painted with colors.accent '
                            f'(use colors.accentText)')
    return problems


def dart_files(roots):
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


def semantic_text_lines(src):
    """Lines where the accent or a semantic colour is used as text."""
    masked = mask(src)
    hits = []
    for m in TEXT_STYLE.finditer(masked):
        end = close_of(masked, m.end() - 1)
        if PLAIN_ACCENT.search(masked[m.end():end + 1]):
            hits.append(src.count('\n', 0, m.start()) + 1)
    for m in TEXT_PROPERTY.finditer(masked):
        hits.append(src.count('\n', 0, m.start()) + 1)
    return sorted(set(hits))


def semantic_colour_text_lines(src):
    """Lines where a semantic colour paints text instead of a fill or icon."""
    masked = mask(src)
    hits = []
    for m in TEXT_STYLE.finditer(masked):
        end = close_of(masked, m.end() - 1)
        if SEMANTIC_COLOR.search(masked[m.end():end + 1]):
            hits.append(src.count('\n', 0, m.start()) + 1)
    for m in SEMANTIC_TEXT_PROPERTY.finditer(masked):
        hits.append(src.count('\n', 0, m.start()) + 1)
    return sorted(set(hits))


def analyse_semantic_text(roots):
    problems = []
    for path in dart_files(roots):
        with open(path, encoding='utf-8') as fh:
            src = fh.read()
        for line in semantic_colour_text_lines(src):
            problems.append(f'{path}:{line}: text painted with a semantic '
                            f'colour (keep the colour in the icon or fill)')
    return problems


SELFTEST_GOOD = '''
class BrainColors {
  factory BrainColors.light() {
    return BrainColors(
      scaffoldBackground: const Color(0xFFF8F9FA),
      surface: const Color(0xFFF4F4F5),
      card: const Color(0xFFFFFFFF),
      cardElevated: const Color(0xFFFFFFFF),
      textPrimary: const Color(0xFF18181B),
      textSecondary: const Color(0xFF52525B),
      textTertiary: const Color(0xFF6E6E78),
      onAccent: _readableOn(accent),
    );
  }
  factory BrainColors.dark({Color accent = const Color(0xFF9D4EDD)}) {
    return BrainColors(
      scaffoldBackground: const Color(0xFF09090B),
      surface: const Color(0xFF141416),
      card: const Color(0xFF1C1C20),
      cardElevated: const Color(0xFF242428),
      textPrimary: const Color(0xFFFAFAFA),
      textSecondary: const Color(0xFFA1A1AA),
      textTertiary: const Color(0xFF8A8A94),
      onAccent: _readableOn(accent),
    );
  }
  static Color _readableOn(Color fill) =>
      fill.computeLuminance() > 0.1791 ? Colors.black : Colors.white;
}
'''

SELFTEST_LIGHT_TERCIARY = SELFTEST_GOOD.replace('0xFF6E6E78',
                                                '0xFFA1A1AA')
SELFTEST_OLD_THRESHOLD = SELFTEST_GOOD.replace('0.1791', '0.52')
SELFTEST_ACCENT_GOOD = '''
class BrainColors {
  static const Color _lightSurface = Color(0xFFF4F4F5);
  static const Color _darkElevated = Color(0xFF242428);
  static const List<Color> offeredAccents = [
    Color(0xFF9D4EDD),
    Color(0xFF84CC16),
  ];
  factory BrainColors.light({Color accent = const Color(0xFF9D4EDD)}) {
    return BrainColors(
      accentText: _accentTextOn(accent, _lightSurface),
    );
  }
  factory BrainColors.dark({Color accent = const Color(0xFF9D4EDD)}) {
    return BrainColors(
      accentText: _accentTextOn(accent, _darkElevated),
    );
  }
  static Color _accentTextOn(Color accent, Color background) {
    const target = 4.6;
    if (_contrast(accent, background) >= target) return accent;
    final towardsWhite = background.computeLuminance() < 0.5;
    final destination = towardsWhite ? Colors.white : Colors.black;
    for (var step = 1; step <= 100; step++) {
      final candidate = Color.lerp(accent, destination, step / 100);
      if (candidate != null && _contrast(candidate, background) >= target) {
        return candidate;
      }
    }
    return destination;
  }
}
'''

SELFTEST_ACCENT_MISSING = SELFTEST_ACCENT_GOOD.replace(
    'accentText: _accentTextOn(accent, _darkElevated),',
    'accentText: accent,')

# The derivation ignores the background: both themes get the light value.
SELFTEST_ACCENT_IGNORES_BACKGROUND = SELFTEST_ACCENT_GOOD.replace(
    'accentText: _accentTextOn(accent, _darkElevated),',
    'accentText: _accentTextOn(accent, _lightSurface),')

# The helper stops interpolating: a hand-picked colour that happens to pass
# today is exactly what the checker must refuse.
SELFTEST_ACCENT_FIXED = SELFTEST_ACCENT_GOOD.replace(
    '''    for (var step = 1; step <= 100; step++) {
      final candidate = Color.lerp(accent, destination, step / 100);''',
    '    for (var step = 1; step <= 1; step++) {')

SELFTEST_USAGE_GOOD = '''
TextStyle(fontSize: 12, color: colors.accentText),
TextStyle(fontSize: 12, color: colors.textPrimary),
Container(
  decoration: BoxDecoration(color: colors.accent.withValues(alpha: 0.12)),
),
TabBar(labelColor: colors.accentText, tabs: const []),
'''

SELFTEST_USAGE_LABEL = '''
TabBar(labelColor: colors.accent, tabs: const []),
'''

SELFTEST_USAGE_STYLE = '''
Text('x', style: TextStyle(fontSize: 12, color: colors.accent)),
'''

SELFTEST_THEME_GOOD = '''
textPrimary: colors.textPrimary,
textSecondary: colors.textSecondary,
textTertiary: colors.textTertiary,
'''

SELFTEST_THEME_LITERAL = '''
textPrimary: const Color(0xFF18181B),
textSecondary: colors.textSecondary,
textTertiary: colors.textTertiary,
'''

SELFTEST_SEMANTIC_GOOD = '''
Text('x', style: TextStyle(fontSize: 12, color: colors.textPrimary)),
Icon(Icons.delete, color: colors.red),
TextButton(style: TextButton.styleFrom(foregroundColor: colors.textPrimary)),
'''

SELFTEST_SEMANTIC_STYLE = '''
Text('x', style: TextStyle(fontSize: 12, color: colors.red)),
'''

SELFTEST_SEMANTIC_BUTTON = '''
TextButton(style: TextButton.styleFrom(foregroundColor: colors.red)),
'''

SELFTEST_SEMANTIC_ICON = '''
Icon(Icons.delete, color: colors.red),
'''

SELFTEST_ACCENT_TERNARY = '''
Text('x', style: TextStyle(color: flag ? colors.accent : colors.textPrimary)),
'''

SELFTEST_SEMANTIC_TERNARY = '''
Text('x', style: TextStyle(color: flag ? colors.red : colors.green)),
'''


def selftest():
    cases = [
        ('good palette', analyse_palette, SELFTEST_GOOD, 0),
        ('light tertiary too pale', analyse_palette, SELFTEST_LIGHT_TERCIARY, 4),
        ('old 0.52 threshold', analyse_palette, SELFTEST_OLD_THRESHOLD, 1),
        ('theme from palette', analyse_theme, SELFTEST_THEME_GOOD, 0),
        ('theme literal (bad)', analyse_theme, SELFTEST_THEME_LITERAL, 1),
        ('accent text derived', analyse_accent_text, SELFTEST_ACCENT_GOOD, 0),
        ('accent text missing', analyse_accent_text, SELFTEST_ACCENT_MISSING, 1),
        ('accent text ignores background', analyse_accent_text,
         SELFTEST_ACCENT_IGNORES_BACKGROUND, 1),
        ('accent text helper rewritten', analyse_accent_text,
         SELFTEST_ACCENT_FIXED, 1),
        ('semantic text good', lambda src: semantic_colour_text_lines(src),
         SELFTEST_SEMANTIC_GOOD, 0),
        ('semantic text style (bad)', lambda src: semantic_colour_text_lines(src),
         SELFTEST_SEMANTIC_STYLE, 1),
        ('semantic text button (bad)',
         lambda src: semantic_colour_text_lines(src),
         SELFTEST_SEMANTIC_BUTTON, 1),
        ('semantic icon is fine', lambda src: semantic_colour_text_lines(src),
         SELFTEST_SEMANTIC_ICON, 0),
        ('accent text in ternary (bad)', semantic_text_lines,
         SELFTEST_ACCENT_TERNARY, 1),
        ('semantic text in ternary (bad)', semantic_colour_text_lines,
         SELFTEST_SEMANTIC_TERNARY, 1),
    ]
    failures = 0
    for name, fn, src, expected in cases:
        problems = fn(src)
        ok = len(problems) == expected
        if not ok:
            failures += 1
        print(f"  {'ok ' if ok else 'FAIL'} {name}: {len(problems)} problem(s), "
              f"expected {expected}" + ('' if ok else f' -> {problems}'))
    print(f'selftest: {len(cases) - failures}/{len(cases)} ok')
    return 1 if failures else 0


def main():
    if '--selftest' in sys.argv[1:]:
        return selftest()
    with open(PALETTE, encoding='utf-8') as fh:
        palette = fh.read()
    with open(THEME, encoding='utf-8') as fh:
        theme = fh.read()
    roots = [a for a in sys.argv[1:] if not a.startswith('-')] or [SUBTREE]
    problems = (analyse_palette(palette) + analyse_theme(theme)
                + analyse_accent_text(palette) + analyse_accent_usage(roots)
                + analyse_semantic_text(roots))
    for problem in problems:
        print(problem)
    print(f'{len(problems)} contrast problem(s).')
    return 1 if problems else 0


if __name__ == '__main__':
    sys.exit(main())
