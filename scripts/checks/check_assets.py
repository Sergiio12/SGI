#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Report asset references that cannot be satisfied by the repository.

Three ways an image or font breaks a release without anyone touching Dart:

  1. `Image.asset('assets/…')` for a file that is not in the repository.
     Optional assets must be listed in ALLOW with the reason; a new missing
     reference forces a decision.
  2. a font file declared in `pubspec.yaml` that does not exist. `flutter
     build` fails with an unhelpful message, after the whole build.
  3. a font family offered in Settings (`BrainTypography.availableFamilies`)
     that `pubspec.yaml` does not declare. The setting saves and applies, no
     error is shown, and the text silently keeps the default family.

Usage:  python3 scripts/checks/check_assets.py [repo root]
        python3 scripts/checks/check_assets.py --selftest
"""
import os
import re
import sys
import tempfile

ASSET_LITERAL = re.compile(r"'(assets/[^']+)'")
FONT_ASSET = re.compile(r'^\s*-\s+asset:\s*(\S+)\s*$', re.M)
FONT_FAMILY = re.compile(r'^\s*-\s+family:\s*(\S+)\s*$', re.M)
AVAILABLE_FAMILIES = re.compile(r'availableFamilies\s*=\s*\[(.*?)\]', re.S)

# Assets the app is designed to run without. Each one needs a visible fallback
# in the widget that renders it; keep this list empty when every referenced
# asset ships in the repository.
ALLOW = {}


def dart_files(root):
    for dirpath, dirnames, filenames in os.walk(os.path.join(root, 'lib')):
        dirnames[:] = [d for d in dirnames if d not in ('.git', '.dart_tool')]
        for name in sorted(filenames):
            if name.endswith('.dart'):
                yield os.path.join(dirpath, name)


def declared_fonts(pubspec_text):
    """(family, asset) pairs in declaration order."""
    families = []
    for match in FONT_FAMILY.finditer(pubspec_text):
        families.append((match.start(), match.group(1)))
    assets = [(m.start(), m.group(1)) for m in FONT_ASSET.finditer(pubspec_text)]
    pairs = []
    for index, (start, family) in enumerate(families):
        end = families[index + 1][0] if index + 1 < len(families) else len(pubspec_text)
        for asset_start, asset in assets:
            if start < asset_start < end:
                pairs.append((family, asset))
    return pairs


def scan(root):
    missing_assets = []
    for path in dart_files(root):
        src = open(path, encoding='utf-8', errors='replace').read()
        for match in ASSET_LITERAL.finditer(src):
            asset = match.group(1)
            if os.path.isfile(os.path.join(root, asset)):
                continue
            if asset in ALLOW:
                continue
            line = src[:match.start()].count('\n') + 1
            missing_assets.append('%s:%d  %s is not in the repository and is '
                                  'not listed in ALLOW' % (path, line, asset))

    missing_fonts = []
    font_families = set()
    pubspec_path = os.path.join(root, 'pubspec.yaml')
    if os.path.isfile(pubspec_path):
        pubspec = open(pubspec_path, encoding='utf-8').read()
        for family, asset in declared_fonts(pubspec):
            font_families.add(family)
            if not os.path.isfile(os.path.join(root, asset)):
                missing_fonts.append('%s: font file %s (%s) does not exist'
                                     % (pubspec_path, asset, family))

    unoffered = []
    typography = os.path.join(root, 'lib/config/design/typography.dart')
    if os.path.isfile(typography):
        src = open(typography, encoding='utf-8').read()
        match = AVAILABLE_FAMILIES.search(src)
        if not match:
            # Renaming the offered-families list must not silently disable
            # this check: Settings would offer families pubspec never declared.
            unoffered.append(
                '%s: could not find the offered font-families list '
                '(AVAILABLE_FAMILIES)' % typography)
        else:
            offered = re.findall(r"'([^']+)'", match.group(1))
            for family in offered:
                if family not in font_families:
                    line = src[:match.start()].count('\n') + 1
                    unoffered.append(
                        '%s:%d  offered family %r is not declared in pubspec.yaml'
                        % (typography, line, family))
    return missing_assets, missing_fonts, unoffered


def write_fixture(base, files):
    for name, body in files.items():
        path = os.path.join(base, name)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, 'w', encoding='utf-8') as handle:
            handle.write(body)


def selftest() -> int:
    with tempfile.TemporaryDirectory() as tmp:
        write_fixture(tmp, {
            'pubspec.yaml': '''flutter:
  assets:
    - assets/present.png
  fonts:
    - family: Present
      fonts:
        - asset: assets/fonts/Present.ttf
    - family: Missing
      fonts:
        - asset: assets/fonts/Missing.ttf
''',
            'assets/present.png': 'x',
            'assets/fonts/Present.ttf': 'x',
            'lib/config/design/typography.dart': '''
class BrainTypography {
  static const List<String> availableFamilies = [
    'Present',
    'Absent',
  ];
}
''',
            'lib/good.dart': "Widget a() => Image.asset('assets/present.png');",
            'lib/bad.dart': "Widget b() => Image.asset('assets/gone.png');",
        })
        missing_assets, missing_fonts, unoffered = scan(tmp)

    expected = (1, 1, 1)
    got = (len(missing_assets), len(missing_fonts), len(unoffered))
    if got != expected:
        print('selftest FAILED: missing assets/fonts/unoffered %s, expected %s'
              % (got, expected))
        for line in missing_assets + missing_fonts + unoffered:
            print('  ' + line)
        return 1
    print('selftest OK (1 unlisted asset, 1 absent font file, 1 family offered '
          'but not declared; the present ones are clean)')
    return 0


def main() -> int:
    if sys.argv[1:] == ['--selftest']:
        return selftest()
    root = sys.argv[1] if len(sys.argv) > 1 else '.'
    missing_assets, missing_fonts, unoffered = scan(root)
    for line in missing_assets + missing_fonts + unoffered:
        print(line)
    print('\n%d unlisted asset reference(s), %d declared font file(s) absent, '
          '%d offered family(ies) not declared.'
          % (len(missing_assets), len(missing_fonts), len(unoffered)))
    return 1 if (missing_assets or missing_fonts or unoffered) else 0


if __name__ == '__main__':
    sys.exit(main())
