// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/config/routes.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/core/license_catalog.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/screen/settings/licenses_screen.dart';

const _longName =
    'very_long_package_name_for_layout_checking_that_it_never_overflows_a_small_phone_screen';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  String? clipboardText;

  setUp(() {
    clipboardText = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            final data = call.arguments as Map<Object?, Object?>;
            clipboardText = data['text'] as String?;
          }
          return null;
        });
    LicenseRegistry.reset();
    LicenseRegistry.addLicense(
      () => Stream.fromIterable(const [
        LicenseEntryWithLineBreaks(
          ['alpha_pkg'],
          'MIT License\n\nCopyright (c) 2026 Alpha\n\n'
          'Permission is hereby granted, free of charge, to any person '
          'obtaining a copy of this software.',
        ),
        LicenseEntryWithLineBreaks(
          ['alpha_pkg'],
          'MIT License\n\nCopyright (c) 2026 Alpha\n\n'
          'Permission is hereby granted, free of charge, to any person '
          'obtaining a copy of this software.',
        ),
        LicenseEntryWithLineBreaks(
          ['beta_pkg'],
          'Apache License\nVersion 2.0, January 2004\n\n'
          'Licensed under the Apache License, Version 2.0.',
        ),
        LicenseEntryWithLineBreaks(
          ['beta_pkg'],
          'MIT License\n\n'
          'Permission is hereby granted, free of charge, to any person '
          'obtaining a copy.',
        ),
        LicenseEntryWithLineBreaks(
          ['gamma_pkg', 'delta_pkg'],
          'BSD 3-Clause License\n\nCopyright (c) 2026 Gamma\n\n'
          'Redistribution and use in source and binary forms, with or '
          'without modification, are permitted provided that the '
          'conditions are met. Neither the name of the copyright holder '
          'nor the names of its contributors may be used to endorse or '
          'promote products.',
        ),
        LicenseEntryWithLineBreaks(
          ['Inter', 'Roboto', 'Nunito', 'Lora', 'Poppins'],
          'Fonts bundled with SGI (assets/fonts/)\n\n'
          'SIL OPEN FONT LICENSE Version 1.1 - 26 February 2007\n\n'
          'Permission is hereby granted, free of charge, to any person '
          'obtaining a copy of the Font Software.',
        ),
        LicenseEntryWithLineBreaks([
          'second_brain',
        ], 'PolyForm Noncommercial License 1.0.0\n\nRequired Notice.'),
        LicenseEntryWithLineBreaks(
          [_longName],
          'ISC License\n\n'
          'Permission to use, copy, modify, and/or distribute this '
          'software for any purpose with or without fee is hereby granted.',
        ),
      ]),
    );
  });

  tearDown(() {
    LicenseRegistry.reset();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  Widget app(Widget home) {
    return MaterialApp(
      theme: BrainTheme.darkTheme,
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      onGenerateRoute: (settings) {
        if (settings.name == AppRoutes.licenseDetail) {
          final component = settings.arguments! as LicenseComponent;
          return MaterialPageRoute(
            builder: (_) => LicenseDetailScreen(component: component),
          );
        }
        return null;
      },
      home: home,
    );
  }

  test(
    'catalog excludes app license, groups fonts, dedupes and sorts',
    () async {
      final catalog = await LicenseCatalog.load();

      expect(catalog.fonts, isNotNull);
      expect(catalog.fonts!.fontFamilies, [
        'Inter',
        'Roboto',
        'Nunito',
        'Lora',
        'Poppins',
      ]);
      expect(catalog.fonts!.types, ['OFL-1.1']);
      expect(catalog.packages.map((p) => p.name).toList(), [
        'alpha_pkg',
        'beta_pkg',
        'delta_pkg',
        'gamma_pkg',
        _longName,
      ]);

      final alpha = catalog.packages.first;
      expect(alpha.documents, hasLength(1));
      expect(alpha.types, ['MIT']);

      final beta = catalog.packages[1];
      expect(beta.documents, hasLength(2));
      expect(beta.types, ['Apache-2.0', 'MIT']);

      final delta = catalog.packages[2];
      expect(delta.types, ['BSD-3-Clause']);
      expect(delta.documents.first.plainText, contains('Redistribution'));
    },
  );

  testWidgets('shows summary, fonts, package groups and hides app license', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(app(const LicensesScreen()));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Third-party licenses'), findsOneWidget);
    expect(find.text('5 packages · 5 fonts'), findsOneWidget);
    expect(find.text('Bundled fonts'), findsOneWidget);
    expect(
      find.text('Inter · Roboto · Nunito · Lora · Poppins'),
      findsOneWidget,
    );

    await tester.scrollUntilVisible(
      find.text('alpha_pkg'),
      200,
      scrollable: find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      ),
    );
    expect(find.text('alpha_pkg'), findsOneWidget);
    expect(find.text('MIT'), findsOneWidget);
    expect(find.text('second_brain'), findsNothing);
    expect(find.textContaining('PolyForm'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('opens bundled fonts detail with the OFL text', (tester) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(app(const LicensesScreen()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Bundled fonts'));
    await tester.pumpAndSettle();

    expect(find.byType(LicenseDetailScreen), findsOneWidget);
    expect(
      find.text('Inter · Roboto · Nunito · Lora · Poppins'),
      findsOneWidget,
    );
    expect(find.text('OFL-1.1'), findsWidgets);
    expect(find.textContaining('SIL OPEN FONT LICENSE'), findsOneWidget);
    expect(find.text('Copy licenses'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('searches by package, license type and clears empty results', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(app(const LicensesScreen()));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'apache');
    await tester.pump();
    expect(find.text('1 result'), findsOneWidget);
    expect(find.text('beta_pkg'), findsOneWidget);
    expect(find.text('alpha_pkg'), findsNothing);
    expect(find.text('Bundled fonts'), findsNothing);

    await tester.enterText(find.byType(TextField), 'ofl');
    await tester.pump();
    expect(find.text('1 result'), findsOneWidget);
    expect(find.text('Bundled fonts'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'zzzz');
    await tester.pump();
    expect(find.text('No results found'), findsOneWidget);
    expect(find.text('No packages or fonts match “zzzz”.'), findsOneWidget);
    expect(find.text('Clear search'), findsOneWidget);

    await tester.tap(find.text('Clear search'));
    await tester.pump();
    expect(find.text('5 packages · 5 fonts'), findsOneWidget);
    expect(find.text('Bundled fonts'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('detail shows every license card and copies all text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final catalog = await LicenseCatalog.load();
    final beta = catalog.packages.firstWhere((p) => p.name == 'beta_pkg');
    await tester.pumpWidget(app(LicenseDetailScreen(component: beta)));
    await tester.pumpAndSettle();

    expect(find.text('beta_pkg'), findsWidgets);
    expect(find.text('2 licenses'), findsOneWidget);
    expect(find.text('Apache-2.0'), findsWidgets);
    expect(find.text('MIT'), findsWidgets);
    expect(find.text('01'), findsOneWidget);
    expect(find.text('02'), findsOneWidget);
    expect(
      find.textContaining('Licensed under the Apache License, Version 2.0'),
      findsOneWidget,
    );

    await tester.tap(find.text('Copy licenses'));
    await tester.pump();
    expect(clipboardText, isNotNull);
    expect(clipboardText, contains('beta_pkg'));
    expect(clipboardText, contains('Apache License'));
    expect(clipboardText, contains('Permission is hereby granted'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('long package names fit on a small phone screen', (tester) async {
    tester.view.physicalSize = const Size(320 * 2, 640 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(app(const LicensesScreen()));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text(_longName),
      300,
      scrollable: find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      ),
    );
    expect(tester.takeException(), isNull);

    final catalog = await LicenseCatalog.load();
    final longComponent = catalog.packages.firstWhere(
      (p) => p.name == _longName,
    );
    await tester.pumpWidget(app(LicenseDetailScreen(component: longComponent)));
    await tester.pumpAndSettle();
    expect(find.text(_longName), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
