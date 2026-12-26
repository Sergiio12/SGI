// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/core/provenance.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/screen/settings/legal_document_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('maps each legal document to its repo asset and GitHub URL', () {
    expect(
      LegalDocumentScreen.assetFor(
        LegalDocumentType.privacyPolicy,
        english: false,
      ),
      'docs/PRIVACY_POLICY.md',
    );
    expect(
      LegalDocumentScreen.assetFor(
        LegalDocumentType.privacyPolicy,
        english: true,
      ),
      'docs/PRIVACY_POLICY_EN.md',
    );
    expect(
      LegalDocumentScreen.assetFor(
        LegalDocumentType.legalNotice,
        english: false,
      ),
      'docs/LEGAL_NOTICE.md',
    );
    expect(
      LegalDocumentScreen.assetFor(
        LegalDocumentType.legalNotice,
        english: true,
      ),
      'docs/LEGAL_NOTICE_EN.md',
    );
    expect(
      LegalDocumentScreen.assetFor(
        LegalDocumentType.termsOfUse,
        english: false,
      ),
      'docs/EULA_BINARIOS.md',
    );
    expect(
      LegalDocumentScreen.assetFor(LegalDocumentType.termsOfUse, english: true),
      'docs/EULA_BINARIOS_EN.md',
    );
    expect(
      LegalDocumentScreen.repositoryUrlFor(
        LegalDocumentType.privacyPolicy,
        english: false,
      ),
      SgiProvenance.privacyPolicyUrl,
    );
    expect(
      LegalDocumentScreen.repositoryUrlFor(
        LegalDocumentType.privacyPolicy,
        english: true,
      ),
      SgiProvenance.privacyPolicyUrlEn,
    );
    expect(
      LegalDocumentScreen.repositoryUrlFor(
        LegalDocumentType.legalNotice,
        english: false,
      ),
      SgiProvenance.legalNoticeUrl,
    );
    expect(
      LegalDocumentScreen.repositoryUrlFor(
        LegalDocumentType.legalNotice,
        english: true,
      ),
      SgiProvenance.legalNoticeUrlEn,
    );
    expect(
      LegalDocumentScreen.repositoryUrlFor(
        LegalDocumentType.termsOfUse,
        english: false,
      ),
      SgiProvenance.termsOfUseUrl,
    );
    expect(
      LegalDocumentScreen.repositoryUrlFor(
        LegalDocumentType.termsOfUse,
        english: true,
      ),
      SgiProvenance.termsOfUseUrlEn,
    );
  });

  testWidgets('renders Markdown legal text without raw markup characters', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: LegalDocumentScreen(type: LegalDocumentType.privacyPolicy),
      ),
    );
    await tester.pumpAndSettle();

    final plain = tester
        .widgetList<RichText>(find.byType(RichText))
        .map((widget) => widget.text.toPlainText())
        .join('\n');
    expect(plain, contains('Política de privacidad de SGI'));
    expect(plain, contains('Versión: 2.2'));
    expect(plain, contains('versión en inglés'));
    expect(plain, isNot(contains('**')));
    expect(plain, isNot(contains('`')));
    expect(plain, isNot(contains('|---')));
    expect(plain, isNot(contains('PRIVACY_POLICY_EN.md')));
    expect(find.text('Ver en el repositorio'), findsWidgets);
    expect(find.byTooltip('Ver en el repositorio'), findsOneWidget);
  });

  testWidgets('serves the English legal assets in English locale', (
    tester,
  ) async {
    Future<void> pumpDocument(LegalDocumentType type) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: LegalDocumentScreen(key: ValueKey(type), type: type),
        ),
      );
      await tester.pumpAndSettle();
    }

    String plainText() => tester
        .widgetList<RichText>(find.byType(RichText))
        .map((widget) => widget.text.toPlainText())
        .join('\n');

    await pumpDocument(LegalDocumentType.privacyPolicy);
    expect(plainText(), contains('SGI Privacy Policy'));
    expect(plainText(), contains('Version: 2.2'));
    expect(find.text('View in repository'), findsWidgets);

    await pumpDocument(LegalDocumentType.legalNotice);
    expect(plainText(), contains('SGI Legal Notice'));
    expect(plainText(), contains('Version: 2.2'));
    expect(find.text('View in repository'), findsWidgets);

    await pumpDocument(LegalDocumentType.termsOfUse);
    expect(plainText(), contains('SGI Official Binary Terms of Use'));
    expect(plainText(), contains('Version: 2.2'));
    expect(find.text('View in repository'), findsWidgets);
  });
}
