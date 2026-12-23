#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Report appearance settings that update a static and never repaint.

`BrainTheme` and `BrainTypography` keep the live appearance in static fields and
build the `ThemeData` from them. `SettingsProvider` pushes each setting into
those fields and clears the cached theme, which looks like enough. It is not:
the cache is only re-read when something rebuilds `MaterialApp`, and the root
widget rebuilds on exactly the values its `context.select`s name.

Five settings were in that hole — corner radius, animation speed, OLED black,
reduced transparency and the font family — so changing them invalidated a cache
nobody read again: the screen kept the previous theme until a theme toggle, a
rotation or a restart. The font had a second bug on top: it only reached
`BrainTypography`, which does not clear the cache, so even a rebuild reused the
family baked into the cached `ThemeData`.

Rules:

  * every `BrainTheme.updateX`/`BrainTypography.updateX` that the settings
    provider performs must correspond to a getter selected (or watched) in
    `lib/app.dart`;
  * the provider must not call `BrainTypography.updateFontFamily` directly: it
    has to go through `BrainTheme.updateFontFamily`, which is the one that
    clears the cache;
  * `_buildTheme` must pass the OLED flag to `BrainColors.dark`, otherwise the
    theme background is black and every screen painting with
    `colors.scaffoldBackground` stays a shade lighter.

Usage:  python3 scripts/checks/check_theme_rebuild.py
        python3 scripts/checks/check_theme_rebuild.py --selftest
"""
import re
import sys

PROVIDER = 'lib/providers/settings_provider.dart'
APP = 'lib/app.dart'
THEME = 'lib/config/theme.dart'
PALETTE = 'lib/config/design/app_colors.dart'

# `update*` called by the provider -> the getter whose change has to reach the
# root widget for the new value to be painted.
INPUTS = {
    'updateAccentColor': 'accentColor',
    'updateCompactMode': 'compactMode',
    'updateReduceMotion': 'reduceMotion',
    'updateCornerRadius': 'cornerRadius',
    'updateAnimationSpeed': 'animationSpeed',
    'updateOledBlack': 'oledBlack',
    'updateReduceTransparency': 'reduceTransparency',
    'updateFontFamily': 'fontFamily',
    'updateBrightness': 'themeMode',
}

UPDATE_CALL = re.compile(r'\b(BrainTheme|BrainTypography)\.(update\w+)\s*\(')
SELECT = re.compile(
    r'context\.select<\s*SettingsProvider\s*,\s*[^>]+>\s*\(\s*\(\s*\w+\s*\)\s*'
    r'=>\s*\w+\.(\w+)\s*,?\s*\)')
WATCH = re.compile(r'context\.watch<\s*SettingsProvider\s*>')
OLED_PASSED = re.compile(r'BrainColors\.dark\([^;]*?oledBlack:\s*_oledBlack')
OLED_DEFINED = re.compile(r'bool\s+oledBlack')


def analyse(provider_src, app_src, theme_src, palette_src):
    problems = []

    called = set()
    direct_font = False
    for m in UPDATE_CALL.finditer(provider_src):
        owner, name = m.group(1), m.group(2)
        if owner == 'BrainTypography' and name == 'updateFontFamily':
            direct_font = True
        if name in INPUTS:
            called.add(INPUTS[name])
    if direct_font:
        problems.append(
            f'{PROVIDER}: calls BrainTypography.updateFontFamily directly; '
            f'use BrainTheme.updateFontFamily so the theme cache is cleared')

    selected = set(SELECT.findall(app_src))
    if WATCH.search(app_src):
        selected = set(INPUTS.values())

    for getter in sorted(called):
        if getter not in selected:
            problems.append(
                f'{APP}: does not select `{getter}`; changing it clears the '
                f'theme cache but nothing rebuilds MaterialApp, so the new '
                f'theme is not painted until something else rebuilds')

    if not OLED_DEFINED.search(palette_src):
        problems.append(f'{PALETTE}: BrainColors.dark has no oledBlack '
                        f'parameter')
    if not OLED_PASSED.search(theme_src):
        problems.append(
            f'{THEME}: _buildTheme does not pass `oledBlack: _oledBlack` to '
            f'BrainColors.dark; the theme background goes black while '
            f'colors.scaffoldBackground stays near-black')
    return problems


PROVIDER_GOOD = '''
Future<void> setOledBlack(bool value) async {
  BrainTheme.updateOledBlack(value);
  notifyListeners();
}
Future<void> setFontFamily(String value) async {
  BrainTheme.updateFontFamily(value);
}
'''

PROVIDER_DIRECT_FONT = PROVIDER_GOOD.replace(
    'BrainTheme.updateFontFamily(value);',
    'BrainTypography.updateFontFamily(value);')

APP_GOOD = '''
Widget build(BuildContext context) {
  final themeMode = context.select<SettingsProvider, ThemeMode>((s) => s.themeMode);
  final oledBlack = context.select<SettingsProvider, bool>((s) => s.oledBlack);
  final fontFamily = context.select<SettingsProvider, String>((s) => s.fontFamily);
  return MaterialApp(themeMode: themeMode);
}
'''

APP_MISSING_OLED = APP_GOOD.replace(
    '  final oledBlack = context.select<SettingsProvider, bool>((s) => s.oledBlack);\n',
    '')

PALETTE_GOOD = '''
class BrainColors {
  factory BrainColors.dark({
    Color accent = const Color(0xFF9D4EDD),
    bool oledBlack = false,
  }) => BrainColors();
}
'''

THEME_GOOD = '''
ThemeData _buildTheme(Brightness brightness) {
  final colors = BrainColors.dark(accent: _accentColor, oledBlack: _oledBlack);
  return ThemeData();
}
'''

THEME_NO_OLED = THEME_GOOD.replace(
    'BrainColors.dark(accent: _accentColor, oledBlack: _oledBlack)',
    'BrainColors.dark(accent: _accentColor)')


def selftest():
    cases = [
        ('good', [PROVIDER_GOOD, APP_GOOD, THEME_GOOD, PALETTE_GOOD], 0),
        ('no oled select',
         [PROVIDER_GOOD, APP_MISSING_OLED, THEME_GOOD, PALETTE_GOOD], 1),
        ('direct typography',
         [PROVIDER_DIRECT_FONT, APP_GOOD, THEME_GOOD, PALETTE_GOOD], 1),
        ('palette ignores oled',
         [PROVIDER_GOOD, APP_GOOD, THEME_NO_OLED, PALETTE_GOOD], 1),
        ('no oled parameter',
         [PROVIDER_GOOD, APP_GOOD, THEME_GOOD, ''], 1),
    ]
    failures = 0
    for name, sources, expected in cases:
        problems = analyse(*sources)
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
    with open(PROVIDER, encoding='utf-8') as fh:
        provider = fh.read()
    with open(APP, encoding='utf-8') as fh:
        app = fh.read()
    with open(THEME, encoding='utf-8') as fh:
        theme = fh.read()
    with open(PALETTE, encoding='utf-8') as fh:
        palette = fh.read()
    problems = analyse(provider, app, theme, palette)
    for problem in problems:
        print(problem)
    print(f'{len(problems)} appearance setting(s) that never repaint.')
    return 1 if problems else 0


if __name__ == '__main__':
    sys.exit(main())
