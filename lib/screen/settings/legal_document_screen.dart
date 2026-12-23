// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/app_localizations.dart';

enum LegalDocumentType { privacyPolicy, legalNotice, termsOfUse }

/// Renders one of the legal documents bundled with the app, so the texts stay
/// readable offline and do not depend on the repository being public.
class LegalDocumentScreen extends StatefulWidget {
  final LegalDocumentType type;

  const LegalDocumentScreen({super.key, required this.type});

  static String assetFor(LegalDocumentType type, {required bool english}) {
    switch (type) {
      case LegalDocumentType.privacyPolicy:
        return english ? 'docs/PRIVACY_POLICY_EN.md' : 'docs/PRIVACY_POLICY.md';
      case LegalDocumentType.legalNotice:
        return 'docs/LEGAL_NOTICE.md';
      case LegalDocumentType.termsOfUse:
        return 'docs/EULA_BINARIOS.md';
    }
  }

  @override
  State<LegalDocumentScreen> createState() => _LegalDocumentScreenState();
}

class _LegalDocumentScreenState extends State<LegalDocumentScreen> {
  String? _localeCode;
  late Future<String> _text;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final code = Localizations.localeOf(context).languageCode;
    if (_localeCode != code) {
      _localeCode = code;
      _text = rootBundle.loadString(
        LegalDocumentScreen.assetFor(widget.type, english: code == 'en'),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final title = switch (widget.type) {
      LegalDocumentType.privacyPolicy => l10n.privacyPolicy,
      LegalDocumentType.legalNotice => l10n.legalNotice,
      LegalDocumentType.termsOfUse => l10n.termsOfUse,
    };
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(title), backgroundColor: Colors.transparent),
      body: SafeArea(
        top: false,
        child: FutureBuilder<String>(
          future: _text,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError || snapshot.data == null) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    l10n.legalDocumentLoadFailed,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.5,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              );
            }
            return SelectionArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: Text(
                      snapshot.data!,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.55,
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
