#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Check the dependency direction between architectural layers.

The app has one feature module (lib/features/finance) with pure domain, data
and presentation layers, plus the shared layers lib/models, lib/providers,
lib/services, lib/utils, lib/core and lib/widgets. This script fails when a
file imports against those boundaries so the rule stays enforced as the code
grows.

Usage:  python3 scripts/checks/check_architecture.py [repoRoot]
"""
import os
import re
import sys
import tempfile

IMPORT = re.compile(r"^\s*(?:import|export|part)\s+['\"]([^'\"]+)['\"]", re.M)
FEATURE_LAYERS = ('domain', 'data', 'presentation')


def dart_files(root):
    lib = os.path.join(root, 'lib')
    for dirpath, dirnames, filenames in os.walk(lib):
        dirnames[:] = [d for d in dirnames if d not in ('.git', 'build', '.dart_tool')]
        for name in sorted(filenames):
            if name.endswith('.dart'):
                yield os.path.join(dirpath, name)


def resolve(rel_path, imp):
    if imp.startswith('package:second_brain/'):
        return 'lib/' + imp[len('package:second_brain/'):]
    if imp.startswith(('dart:', 'package:')):
        return None
    joined = os.path.normpath(os.path.join(os.path.dirname(rel_path), imp))
    return joined.replace(os.sep, '/')


def is_flutter(imp):
    return imp == 'package:flutter' or imp.startswith('package:flutter/')


def is_provider_pkg(imp):
    return imp == 'package:provider' or imp.startswith('package:provider/')


def check_text(rel_path, text):
    """Return a list of human-readable boundary violations for one file."""
    problems = []
    parts = rel_path.split('/')
    if len(parts) < 3 or parts[0] != 'lib':
        return problems
    layer = parts[1]
    feature = parts[2] if layer == 'features' and len(parts) >= 4 else None
    feature_layer = parts[3] if feature and len(parts) >= 5 else None

    if layer == 'features' and not feature:
        return problems

    for match in IMPORT.finditer(text):
        imp = match.group(1)
        target = resolve(rel_path, imp)
        line = text[:match.start()].count('\n') + 1

        def fail(reason):
            problems.append('%s:%d imports %s (%s)' % (rel_path, line, imp, reason))

        if feature:
            if target and target.startswith('lib/features/') and not target.startswith('lib/features/%s/' % feature):
                fail('features must not import another feature')
                continue
            if feature_layer == 'domain':
                if is_flutter(imp):
                    fail('domain imports Flutter')
                elif is_provider_pkg(imp):
                    fail('domain imports provider')
                elif target and not (
                    target.startswith('lib/features/%s/domain/' % feature)
                    or target.startswith('lib/models/')
                ):
                    fail('domain may only import its own domain or shared models')
            elif feature_layer == 'data':
                if is_flutter(imp):
                    fail('data imports Flutter')
                elif target and (
                    target.startswith('lib/features/%s/presentation/' % feature)
                    or target.startswith('lib/providers/')
                    or target.startswith('lib/screen/')
                    or target.startswith('lib/widgets/')
                ):
                    fail('data imports presentation/state/UI')
            elif feature_layer == 'presentation':
                if target and target.startswith('lib/screen/%s/' % feature):
                    fail('presentation imports the legacy screen/%s/ tree' % feature)
            continue

        if layer == 'providers':
            if target and (
                target.startswith('lib/screen/')
                or target.startswith('lib/widgets/')
                or re.match(r'lib/features/[^/]+/presentation/', target)
            ):
                fail('providers must not import presentation/screens/widgets')
        elif layer == 'services':
            if target and (
                target.startswith('lib/screen/')
                or target.startswith('lib/widgets/')
                or re.match(r'lib/features/[^/]+/presentation/', target)
            ):
                fail('services must not import presentation/screens/widgets')
        elif layer == 'utils':
            if target and (
                target.startswith('lib/providers/')
                or target.startswith('lib/screen/')
                or target.startswith('lib/widgets/')
                or re.match(r'lib/features/[^/]+/presentation/', target)
            ):
                fail('utils must not import providers/presentation/screens/widgets')
        elif layer == 'models':
            if is_provider_pkg(imp):
                fail('models import provider')
            elif target and (
                target.startswith('lib/providers/')
                or target.startswith('lib/screen/')
                or target.startswith('lib/widgets/')
                or target.startswith('lib/services/')
                or target.startswith('lib/features/')
            ):
                fail('models must not import state/UI/services/features')
        elif layer == 'core':
            if target and (
                target.startswith('lib/screen/')
                or target.startswith('lib/widgets/')
                or target.startswith('lib/providers/')
                or target.startswith('lib/features/')
            ):
                fail('core must not import presentation/state/widgets/features')
    return problems


def scan(root):
    problems = []
    checked = 0
    for path in dart_files(root):
        rel_path = os.path.relpath(path, root).replace(os.sep, '/')
        try:
            with open(path, encoding='utf-8', errors='replace') as handle:
                text = handle.read()
        except OSError as exc:
            problems.append('%s: cannot read file: %s' % (rel_path, exc))
            continue
        checked += 1
        problems.extend(check_text(rel_path, text))
    return problems, checked


def selftest():
    cases = {
        'valid': (
            'lib/features/demo/domain/calc.dart',
            "import '../../../models/item.dart';\nimport 'other.dart';\n",
            False,
        ),
        'domain_flutter': (
            'lib/features/demo/domain/calc.dart',
            "import 'package:flutter/material.dart';\n",
            True,
        ),
        'domain_presentation': (
            'lib/features/demo/domain/calc.dart',
            "import '../presentation/view.dart';\n",
            True,
        ),
        'data_provider': (
            'lib/features/demo/data/repo.dart',
            "import '../../../providers/settings_provider.dart';\n",
            True,
        ),
        'presentation_legacy_screen': (
            'lib/features/demo/presentation/view.dart',
            "import '../../../screen/demo/old.dart';\n",
            True,
        ),
        'feature_cross_import': (
            'lib/features/demo/presentation/view.dart',
            "import '../../other/presentation/view.dart';\n",
            True,
        ),
        'provider_presentation': (
            'lib/providers/demo_provider.dart',
            "import '../features/demo/presentation/view.dart';\n",
            True,
        ),
        'service_widget': (
            'lib/services/demo_service.dart',
            "import '../widgets/demo.dart';\n",
            True,
        ),
        'utils_provider': (
            'lib/utils/demo.dart',
            "import '../providers/settings_provider.dart';\n",
            True,
        ),
        'model_provider': (
            'lib/models/item.dart',
            "import '../providers/settings_provider.dart';\n",
            True,
        ),
        'model_flutter_value': (
            'lib/models/item.dart',
            "import 'package:flutter/material.dart';\n",
            False,
        ),
        'core_widget': (
            'lib/core/demo.dart',
            "import '../widgets/demo.dart';\n",
            True,
        ),
    }
    failures = []
    with tempfile.TemporaryDirectory(prefix='sgi-arch-') as tmp:
        for name, (rel_path, text, should_fail) in cases.items():
            problems = check_text(rel_path, text)
            if bool(problems) != should_fail:
                failures.append('%s: expected %s, got %s' % (
                    name, 'violation' if should_fail else 'clean', problems or 'clean'))
        # Also exercise the file scanner through a real temporary lib tree.
        os.makedirs(os.path.join(tmp, 'lib', 'features', 'demo', 'domain'))
        with open(os.path.join(tmp, 'lib', 'features', 'demo', 'domain', 'calc.dart'), 'w', encoding='utf-8') as handle:
            handle.write("import 'package:flutter/material.dart';\n")
        found, checked = scan(tmp)
        if checked != 1 or not found:
            failures.append('scanner selftest failed: checked=%d found=%s' % (checked, found))
    for failure in failures:
        print('  FAIL ' + failure)
    if failures:
        return 1
    print('  selftest OK (%d boundary cases; scanner checked 1 file)' % len(cases))
    return 0


def main():
    args = sys.argv[1:]
    if '--selftest' in args:
        return selftest()
    root = next((arg for arg in args if not arg.startswith('--')), os.path.dirname(
        os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
    problems, checked = scan(root)
    for problem in problems:
        print('  ' + problem)
    if problems:
        print('\nArchitecture boundaries: %d problem(s) in %d file(s)' % (len(problems), checked))
        return 1
    print('Architecture boundaries: OK \u2014 %d Dart file(s) checked' % checked)
    return 0


if __name__ == '__main__':
    sys.exit(main())
