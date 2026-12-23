// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/core/provenance.dart';
import 'package:second_brain/l10n/app_localizations_en.dart';
import 'package:second_brain/utils/support_email.dart';

void main() {
  test('spaces use %20 instead of form-style plus signs', () {
    final uri = buildSupportEmailUri(
      to: 'help@example.com',
      subject: 'SGI support v2.1',
      body: 'Hello, I need help.',
    );

    expect(uri.scheme, 'mailto');
    expect(uri.path, 'help@example.com');
    expect(uri.query, contains('subject=SGI%20support%20v2.1'));
    expect(uri.query, contains('body=Hello%2C%20I%20need%20help.'));
    expect(uri.query, isNot(contains('+')));
  });

  test('line breaks survive as %0A and decode back to newlines', () {
    final uri = buildSupportEmailUri(
      to: 'help@example.com',
      subject: 'Subject',
      body: 'Line one\r\nLine two',
    );

    expect(uri.query, contains('%0A'));
    expect(uri.query, isNot(contains('%0D')));

    final encodedBody = uri.query.split('&body=').last;
    expect(Uri.decodeComponent(encodedBody), 'Line one\nLine two');
  });

  test('non-ASCII text is encoded without being lost', () {
    final uri = buildSupportEmailUri(
      to: 'help@example.com',
      subject: 'Ayuda · SGI',
      body: 'Mañana reviso la configuración.',
    );

    final encodedBody = uri.query.split('&body=').last;
    expect(Uri.decodeComponent(encodedBody), 'Mañana reviso la configuración.');
    expect(uri.query, isNot(contains(' ')));
  });

  test('the body leaves the reply space before the technical block', () {
    final body = buildSupportEmailBody(
      greeting: 'Hola,',
      intro: 'Estoy usando SGI v2.1.15.',
      placeholder: 'Describe el problema.',
      diagnosticsTitle: 'Datos técnicos',
      diagnosticsNote: 'Se incluyen automáticamente.',
      diagnostics: 'Build: 1790509175',
    );

    expect(body, contains('Hola,\n\nEstoy usando SGI v2.1.15.'));
    expect(body, contains('\n---\nDatos técnicos'));
    expect(body, endsWith('Build: 1790509175'));
  });

  test('the developer contact draft carries the build diagnostics', () {
    final l10n = AppLocalizationsEn();
    final uri = buildDeveloperContactUri(
      l10n: l10n,
      version: '2.1.15',
      buildNumber: '1790509175',
      packageName: 'es.sgi.system',
      fingerprint: 'abc123',
    );

    expect(uri.scheme, 'mailto');
    expect(uri.path, SgiProvenance.supportEmail);

    final subject = Uri.decodeComponent(
      uri.query.split('&body=').first.replaceFirst('subject=', ''),
    );
    expect(subject, l10n.aboutEmailSubject('v2.1.15'));

    final body = Uri.decodeComponent(uri.query.split('&body=').last);
    expect(body, contains('SGI v2.1.15+1790509175'));
    expect(body, contains('${l10n.aboutBuild}: 1790509175'));
    expect(body, contains('${l10n.aboutPackage}: es.sgi.system'));
    expect(body, contains('${l10n.provenanceFingerprint}: abc123'));
    expect(body, contains('${l10n.provenanceLicenseId}: '));
  });

  test('an error report email carries the description and stack trace', () {
    final l10n = AppLocalizationsEn();
    final uri = buildErrorReportEmailUri(
      l10n: l10n,
      reference: 'E-0007',
      errorType: 'StateError',
      errorMessage: 'The list was empty.',
      stackTrace: '#0 main (lib/main.dart:10:2)',
      context: {
        'app': {
          'appVersion': '3.4.0',
          'buildNumber': '42',
          'packageName': 'es.sgi.system',
        },
        'device': {'os': 'android', 'osVersion': '15'},
      },
    );

    expect(uri.scheme, 'mailto');
    expect(uri.path, SgiProvenance.supportEmail);
    final subject = Uri.decodeComponent(
      uri.query.split('&body=').first.replaceFirst('subject=', ''),
    );
    expect(subject, l10n.errorReportEmailSubject('E-0007'));

    final body = Uri.decodeComponent(uri.query.split('&body=').last);
    expect(body, contains(l10n.errorReference('E-0007')));
    expect(body, contains('StateError'));
    expect(body, contains('The list was empty.'));
    expect(body, contains('#0 main (lib/main.dart:10:2)'));
    expect(body, contains('v3.4.0+42'));
    expect(body, contains('android 15'));
  });

  test('diagnostics describe the same build for copy and email', () {
    final l10n = AppLocalizationsEn();
    final diagnostics = buildSupportDiagnostics(
      l10n: l10n,
      versionLabel: 'v1.0+7',
      buildNumber: '7',
      packageName: 'es.sgi.system',
      fingerprint: '',
    );

    expect(diagnostics, startsWith('${l10n.appTitle} v1.0+7'));
    expect(diagnostics, contains('${l10n.aboutBuild}: 7'));
    expect(diagnostics, contains('${l10n.aboutPackage}: es.sgi.system'));
    expect(diagnostics, isNot(contains(l10n.provenanceFingerprint)));
  });

  test('support auth code is a compact public SGI-AUTH-1 payload', () {
    const fingerprint =
        'b22bd9062c72c624dc11b3ef3f6e16dd7091e65849f7ef0ac38f6c1da567a451';
    final code = buildSupportAuthCode(
      packageName: 'es.sgi.system',
      version: '7.1.0+1796905844',
      buildNumber: '1796905844',
      commit: '3c47721f38e382b2a14c6c537d0aef759a4629f3',
      fingerprint: fingerprint,
      platform: 'android 16',
    );
    expect(code, startsWith('SGI-AUTH-1:'));
    final token = code.substring('SGI-AUTH-1:'.length);
    expect(token, isNot(contains('=')));
    final decoded =
        jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(token))))
            as Map<String, dynamic>;
    expect(decoded['v'], 1);
    expect(decoded['package'], 'es.sgi.system');
    expect(decoded['version'], '7.1.0+1796905844');
    expect(decoded['build'], '1796905844');
    expect(decoded['commit'], '3c47721f38e382b2a14c6c537d0aef759a4629f3');
    expect(decoded['fingerprint'], fingerprint);
    expect(decoded['author'], SgiProvenance.author);
    expect(decoded['license'], SgiProvenance.licenseId);
    expect(decoded['platform'], 'android 16');
  });

  test('diagnostics append the support auth code only when present', () {
    final l10n = AppLocalizationsEn();
    final withCode = buildSupportDiagnostics(
      l10n: l10n,
      versionLabel: 'v1.0+7',
      buildNumber: '7',
      packageName: 'es.sgi.system',
      fingerprint: 'abc123',
      authCode: 'SGI-AUTH-1:token',
    );
    expect(withCode, endsWith('SGI-AUTH-1:token'));
    final withoutCode = buildSupportDiagnostics(
      l10n: l10n,
      versionLabel: 'v1.0+7',
      buildNumber: '7',
      packageName: 'es.sgi.system',
      fingerprint: 'abc123',
    );
    expect(withoutCode, isNot(contains('SGI-AUTH-1')));
  });
}
