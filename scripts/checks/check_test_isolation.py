#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Report tests that build the real encrypted storage with nothing to point it at.

`StorageEngine` resolves its root directory inside `init()`, which asks
`path_provider` for the documents directory. That channel does not exist under
`flutter test`, so an engine constructed and never initialised only works while
nothing reads or writes. The first write (settings flush 1.5 s after a toggle)
then fails in the background: the test keeps passing while an error is logged,
or fails with `MissingPluginException` depending on the host. Twenty-four
widget tests were in exactly that state, each building
`SettingsStorage(StorageEngine())`; they now use the in-memory double in
`test/helpers/`.

Two rules:

  * a test that constructs `StorageEngine` must also call `init(rootPath: ...)`
    in the same file — the storage tests pass a temporary directory, which is
    the legitimate way to exercise the real engine;
  * a test must not construct `PlatformSecureValueStore`, which is a platform
    channel as well. `test/helpers/memory_secure_value_store.dart` exists for
    that.

Usage:  python3 scripts/checks/check_test_isolation.py [root ...]
        python3 scripts/checks/check_test_isolation.py --selftest
"""
import os
import re
import sys
import tempfile

# `InMemoryStorageEngine(` must not count: the lookbehind keeps the doubled
# class out of the match.
ENGINE = re.compile(r'(?<![A-Za-z_])StorageEngine\s*\(')
INIT_ROOT = 'init(rootPath:'
PLATFORM_STORE = re.compile(r'(?<![A-Za-z_])PlatformSecureValueStore\s*\(')


def collect_files(roots):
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


def scan(files):
    engine_hits = []
    store_hits = []
    for path in files:
        src = open(path, encoding='utf-8', errors='replace').read()
        if INIT_ROOT not in src:
            for match in ENGINE.finditer(src):
                line = src[:match.start()].count('\n') + 1
                engine_hits.append(
                    '%s:%d  real StorageEngine without init(rootPath:)' % (path, line))
        for match in PLATFORM_STORE.finditer(src):
            line = src[:match.start()].count('\n') + 1
            store_hits.append(
                '%s:%d  PlatformSecureValueStore in a test' % (path, line))
    return engine_hits, store_hits


SELFTEST_FILES = {
    'good_test.dart': '''
void main() {
  test('real engine against a temporary directory', () async {
    final engine = StorageEngine();
    await engine.init(rootPath: temp.path);
    final store = SettingsStorage(engine);
  });
}
''',
    'bad_engine_test.dart': '''
void main() {
  test('settings without a root', () {
    final settings = SettingsProvider(storage: SettingsStorage(StorageEngine()));
  });
}
''',
    'bad_store_test.dart': '''
void main() {
  test('platform store', () {
    final provider = SettingsProvider(
      storage: InMemorySettingsStorage(),
      secureStore: PlatformSecureValueStore(),
    );
  });
}
''',
}


def selftest() -> int:
    with tempfile.TemporaryDirectory() as tmp:
        for name, body in SELFTEST_FILES.items():
            with open(os.path.join(tmp, name), 'w', encoding='utf-8') as handle:
                handle.write(body)
        engines, stores = scan(collect_files([tmp]))

    expected = (1, 1)
    got = (len(engines), len(stores))
    if got != expected:
        print('selftest FAILED: engines/platform stores %s, expected %s'
              % (got, expected))
        for line in engines + stores:
            print('  ' + line)
        return 1
    print('selftest OK (1 uninitialised engine, 1 platform secure store; '
          'the temporary-directory file is clean)')
    return 0


def main() -> int:
    if sys.argv[1:] == ['--selftest']:
        return selftest()
    roots = sys.argv[1:] or ['test']
    files = collect_files(roots)

    engines, stores = scan(files)

    for hit in engines + stores:
        print(hit)
    print('\n%d test(s) build storage without a usable root, %d use the '
          'platform secure store, in %d file(s).'
          % (len(engines), len(stores), len(files)))
    return 1 if engines or stores else 0


if __name__ == '__main__':
    sys.exit(main())
