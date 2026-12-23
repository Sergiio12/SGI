// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../config/design/app_colors.dart';
import '../../config/design/tokens.dart';
import '../../core/provenance.dart';
import '../../l10n/app_localizations.dart';

/// Informational view of the project license.
///
/// The text comes from the LICENSE asset, so the screen can never drift from
/// the terms. It deliberately has no action buttons: it is a document to read,
/// not a toolkit.
class LicenseScreen extends StatefulWidget {
  const LicenseScreen({super.key});

  @override
  State<LicenseScreen> createState() => _LicenseScreenState();
}

class _LicenseScreenState extends State<LicenseScreen> {
  late final Future<String> _licenseText = rootBundle.loadString('LICENSE');

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.licenseViewerTitle),
        backgroundColor: Colors.transparent,
      ),
      body: SafeArea(
        top: false,
        child: FutureBuilder<String>(
          future: _licenseText,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError || snapshot.data == null) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    l10n.licenseLoadFailed,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.5,
                      color: colors.textSecondary,
                    ),
                  ),
                ),
              );
            }
            final document = _LicenseDocument.parse(snapshot.data!);
            return SelectionArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const _LicenseCover(),
                        const SizedBox(height: 14),
                        const _LicenseScopePanel(),
                        const SizedBox(height: 26),
                        _OfficialTextHeader(
                          sectionCount: document.sections.length,
                        ),
                        const SizedBox(height: 10),
                        for (var i = 0; i < document.sections.length; i++) ...[
                          _LicenseSectionCard(
                            index: i + 1,
                            section: document.sections[i],
                          ),
                          const SizedBox(height: 10),
                        ],
                      ],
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

class _LicenseCover extends StatelessWidget {
  const _LicenseCover();

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 8, 0, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.licenseCoverEyebrow.toUpperCase(),
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
              color: colors.textTertiary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            l10n.licenseCoverKind,
            style: TextStyle(fontSize: 12, color: colors.textSecondary),
          ),
          const SizedBox(height: 10),
          Text(
            l10n.aboutLicenseName,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              height: 1.16,
              letterSpacing: -0.4,
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          _InfoLine(label: 'SPDX', value: SgiProvenance.licenseId),
          const SizedBox(height: 8),
          _InfoLine(
            label: l10n.licenseCopyrightLabel,
            value:
                '© ${SgiProvenance.copyrightYear} '
                '${SgiProvenance.author}',
          ),
          const SizedBox(height: 8),
          _InfoLine(
            label: 'Required Notice',
            value:
                'Copyright (c) ${SgiProvenance.copyrightYear} '
                '${SgiProvenance.author}. All rights reserved.',
          ),
          const SizedBox(height: 8),
          _InfoLine(
            label: l10n.licenseSourceLabel,
            value: 'polyformproject.org/licenses/noncommercial/1.0.0',
          ),
        ],
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  final String label;
  final String value;

  const _InfoLine({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 92,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
              color: colors.textTertiary,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontSize: 11.5,
              height: 1.35,
              color: colors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}

class _LicenseScopePanel extends StatelessWidget {
  const _LicenseScopePanel();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final allowed = _ScopeCard(
          icon: Icons.check_rounded,
          title: l10n.licenseAllowedTitle,
          items: l10n.licenseAllowedItems,
        );
        final forbidden = _ScopeCard(
          icon: Icons.remove_rounded,
          title: l10n.licenseForbiddenTitle,
          items: l10n.licenseForbiddenItems,
        );
        if (constraints.maxWidth < 420) {
          return Column(
            children: [allowed, const SizedBox(height: 10), forbidden],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: allowed),
            const SizedBox(width: 10),
            Expanded(child: forbidden),
          ],
        );
      },
    );
  }
}

class _ScopeCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String items;

  const _ScopeCard({
    required this.icon,
    required this.title,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(BrainRadius.scale(16)),
        border: Border.all(color: colors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: colors.textSecondary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.2,
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final item in items.split('\n'))
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Container(
                      width: 4,
                      height: 4,
                      decoration: BoxDecoration(
                        color: colors.textTertiary,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      item,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.4,
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _OfficialTextHeader extends StatelessWidget {
  final int sectionCount;

  const _OfficialTextHeader({required this.sectionCount});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.licenseOfficialText.toUpperCase(),
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                l10n.licenseOfficialTextNote,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.35,
                  color: colors.textTertiary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Text(
          '$sectionCount',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: colors.textTertiary,
          ),
        ),
      ],
    );
  }
}

class _LicenseSectionCard extends StatelessWidget {
  final int index;
  final _LicenseSection section;

  const _LicenseSectionCard({required this.index, required this.section});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(BrainRadius.scale(16)),
        border: Border.all(color: colors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                index.toString().padLeft(2, '0'),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: colors.textTertiary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  section.title,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    height: 1.25,
                    letterSpacing: -0.1,
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final paragraph in section.paragraphs)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text.rich(
                _LicenseText.spans(
                  paragraph,
                  base: TextStyle(
                    fontSize: 12.5,
                    height: 1.55,
                    color: colors.textSecondary,
                  ),
                  emphasis: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Renders the small amount of emphasis the official Markdown uses
/// (`**bold**` and `***bold italic***`) without changing its words.
abstract final class _LicenseText {
  static final _emphasis = RegExp(r'\*\*\*(.+?)\*\*\*|\*\*(.+?)\*\*');

  static TextSpan spans(
    String text, {
    required TextStyle base,
    required TextStyle emphasis,
  }) {
    final spans = <TextSpan>[];
    var cursor = 0;
    for (final match in _emphasis.allMatches(text)) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, match.start)));
      }
      spans.add(
        TextSpan(text: match.group(1) ?? match.group(2), style: emphasis),
      );
      cursor = match.end;
    }
    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor)));
    }
    return TextSpan(style: base, children: spans);
  }
}

class _LicenseSection {
  final String title;
  final List<String> paragraphs;

  const _LicenseSection({required this.title, required this.paragraphs});
}

class _LicenseDocument {
  static final RegExp _apacheSectionOpen = RegExp(
    r'^\s+(\d+\.\s+[^.]+\.)\s*(.*)$',
  );
  static const Set<String> _apacheBanners = {
    'TERMS AND CONDITIONS FOR USE, REPRODUCTION, AND DISTRIBUTION',
    'END OF TERMS AND CONDITIONS',
  };

  final List<_LicenseSection> sections;

  const _LicenseDocument({required this.sections});

  /// Reads the official document's section structure. PolyForm-era files used
  /// `## ` Markdown headings; the Apache License uses indented `N. Title.`
  /// openers plus all-caps banner lines. Text belonging to each section is
  /// kept exactly as written; only the heading markers are structural.
  static _LicenseDocument parse(String raw) {
    final sections = <_LicenseSection>[];
    _LicenseSection? current;

    void startSection(String title) {
      final section = _LicenseSection(title: title, paragraphs: <String>[]);
      sections.add(section);
      current = section;
    }

    for (final line in raw.replaceAll('\r\n', '\n').split('\n')) {
      final trimmed = line.trim();
      if (trimmed.startsWith('## ')) {
        startSection(trimmed.substring(3).trim());
      } else if (trimmed.isEmpty || trimmed.startsWith('# ')) {
        continue;
      } else {
        // Apache-2.0 openers: `   1. Definitions.`, `   2. Grant of Copyright
        // License. Subject to...` — the title ends at the first sentence.
        final apache = _apacheSectionOpen.firstMatch(line);
        if (apache != null) {
          startSection(apache.group(1)!.trim());
          final rest = (apache.group(2) ?? '').trim();
          if (rest.isNotEmpty) current?.paragraphs.add(rest);
        } else if (_apacheBanners.contains(trimmed) ||
            trimmed.startsWith('APPENDIX: ')) {
          startSection(trimmed);
        } else {
          current?.paragraphs.add(trimmed);
        }
      }
    }
    return _LicenseDocument(sections: sections);
  }
}
