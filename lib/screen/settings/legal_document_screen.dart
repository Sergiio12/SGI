// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import '../../core/provenance.dart';
import '../../l10n/app_localizations.dart';
import '../../utils/external_launcher.dart';
import '../../utils/notification_service_v2.dart';

enum LegalDocumentType { privacyPolicy, legalNotice, termsOfUse }

/// Renders one of the legal documents bundled with the app from the
/// repository's `docs/` Markdown sources, with a direct link to the same file
/// on GitHub. The bundled files are the repository files themselves (see
/// `pubspec.yaml` assets), so the app never keeps a separate legal copy.
class LegalDocumentScreen extends StatefulWidget {
  final LegalDocumentType type;

  const LegalDocumentScreen({super.key, required this.type});

  static String assetFor(LegalDocumentType type, {required bool english}) {
    switch (type) {
      case LegalDocumentType.privacyPolicy:
        return english ? 'docs/PRIVACY_POLICY_EN.md' : 'docs/PRIVACY_POLICY.md';
      case LegalDocumentType.legalNotice:
        return english ? 'docs/LEGAL_NOTICE_EN.md' : 'docs/LEGAL_NOTICE.md';
      case LegalDocumentType.termsOfUse:
        return english ? 'docs/EULA_BINARIOS_EN.md' : 'docs/EULA_BINARIOS.md';
    }
  }

  static String repositoryUrlFor(
    LegalDocumentType type, {
    required bool english,
  }) {
    switch (type) {
      case LegalDocumentType.privacyPolicy:
        return english
            ? SgiProvenance.privacyPolicyUrlEn
            : SgiProvenance.privacyPolicyUrl;
      case LegalDocumentType.legalNotice:
        return english
            ? SgiProvenance.legalNoticeUrlEn
            : SgiProvenance.legalNoticeUrl;
      case LegalDocumentType.termsOfUse:
        return english
            ? SgiProvenance.termsOfUseUrlEn
            : SgiProvenance.termsOfUseUrl;
    }
  }

  @override
  State<LegalDocumentScreen> createState() => _LegalDocumentScreenState();
}

class _LegalDocumentScreenState extends State<LegalDocumentScreen> {
  String? _localeCode;
  bool _english = false;
  late Future<String> _text;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final code = Localizations.localeOf(context).languageCode;
    if (_localeCode != code) {
      _localeCode = code;
      _english = code == 'en';
      _text = rootBundle.loadString(
        LegalDocumentScreen.assetFor(widget.type, english: _english),
      );
    }
  }

  Future<void> _openRepositoryUrl(String url) async {
    final l10n = AppLocalizations.of(context);
    try {
      final launched = await launchExternalUri(Uri.parse(url));
      if (!launched && mounted) showErrorDialog(l10n.aboutLinkFailed);
    } catch (_) {
      if (mounted) showErrorDialog(l10n.aboutLinkFailed);
    }
  }

  void _openRepositoryDocument() {
    unawaited(
      _openRepositoryUrl(
        LegalDocumentScreen.repositoryUrlFor(widget.type, english: _english),
      ),
    );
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
      appBar: AppBar(
        title: Text(title),
        backgroundColor: Colors.transparent,
        actions: [
          IconButton(
            icon: const Icon(Icons.open_in_new_rounded),
            tooltip: l10n.legalViewInRepository,
            onPressed: _openRepositoryDocument,
          ),
        ],
      ),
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
            final asset = LegalDocumentScreen.assetFor(
              widget.type,
              english: _english,
            );
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _SourceBanner(
                        note: l10n.legalSourceNote,
                        actionLabel: l10n.legalViewInRepository,
                        onOpen: _openRepositoryDocument,
                      ),
                      const SizedBox(height: 14),
                      SelectionArea(
                        child: _LegalMarkdownView(
                          data: snapshot.data!,
                          assetPath: asset,
                          onOpenLink: _openRepositoryUrl,
                        ),
                      ),
                    ],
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

class _SourceBanner extends StatelessWidget {
  const _SourceBanner({
    required this.note,
    required this.actionLabel,
    required this.onOpen,
  });

  final String note;
  final String actionLabel;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 6, 4),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(
                  Icons.link_rounded,
                  size: 16,
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  note,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.35,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: onOpen,
              icon: const Icon(Icons.open_in_new_rounded, size: 15),
              label: Text(actionLabel),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                textStyle: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _MdBlockKind { heading1, heading2, heading3, paragraph, bullet, table }

class _MdRun {
  const _MdRun(this.text, {this.bold = false, this.code = false, this.href});

  final String text;
  final bool bold;
  final bool code;
  final String? href;

  _MdRun withLink(String? link) =>
      _MdRun(text, bold: bold, code: code, href: link);
}

class _MdBlock {
  const _MdBlock.text(this.kind, this.runs)
    : header = const [],
      rows = const [];

  const _MdBlock.table(this.header, this.rows)
    : kind = _MdBlockKind.table,
      runs = const [];

  final _MdBlockKind kind;
  final List<_MdRun> runs;
  final List<List<_MdRun>> header;
  final List<List<List<_MdRun>>> rows;
}

/// Small, dependency-free renderer for the Markdown subset used by SGI's
/// legal documents: headings, paragraphs, bullet lists, bold, inline code,
/// links and pipe tables.
abstract final class _LegalMarkdownParser {
  static List<_MdBlock> parse(
    String raw, {
    required String? Function(String href) resolveHref,
  }) {
    final lines = raw
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .split('\n');
    final blocks = <_MdBlock>[];
    var index = 0;
    while (index < lines.length) {
      final line = lines[index].trim();
      if (line.isEmpty) {
        index++;
        continue;
      }
      if (line.startsWith('### ')) {
        blocks.add(
          _MdBlock.text(
            _MdBlockKind.heading3,
            _inline(line.substring(4), resolveHref),
          ),
        );
        index++;
        continue;
      }
      if (line.startsWith('## ')) {
        blocks.add(
          _MdBlock.text(
            _MdBlockKind.heading2,
            _inline(line.substring(3), resolveHref),
          ),
        );
        index++;
        continue;
      }
      if (line.startsWith('# ')) {
        blocks.add(
          _MdBlock.text(
            _MdBlockKind.heading1,
            _inline(line.substring(2), resolveHref),
          ),
        );
        index++;
        continue;
      }
      if (line.startsWith('|')) {
        final tableLines = <String>[];
        while (index < lines.length && lines[index].trim().startsWith('|')) {
          tableLines.add(lines[index].trim());
          index++;
        }
        final rows = tableLines.map(_splitTableRow).toList();
        if (rows.length >= 2 && _isTableSeparator(rows[1])) {
          rows.removeAt(1);
        }
        if (rows.isNotEmpty) {
          final header = rows.first
              .map((cell) => _inline(cell, resolveHref))
              .toList(growable: false);
          final body = rows
              .skip(1)
              .map(
                (row) => row
                    .map((cell) => _inline(cell, resolveHref))
                    .toList(growable: false),
              )
              .toList(growable: false);
          blocks.add(_MdBlock.table(header, body));
        }
        continue;
      }
      if (line.startsWith('- ')) {
        blocks.add(
          _MdBlock.text(
            _MdBlockKind.bullet,
            _inline(line.substring(2), resolveHref),
          ),
        );
        index++;
        continue;
      }
      if (line.startsWith('> ')) {
        blocks.add(
          _MdBlock.text(
            _MdBlockKind.paragraph,
            _inline(line.substring(2), resolveHref),
          ),
        );
        index++;
        continue;
      }
      final paragraph = <String>[line];
      index++;
      while (index < lines.length) {
        final next = lines[index].trim();
        if (next.isEmpty ||
            next.startsWith('#') ||
            next.startsWith('|') ||
            next.startsWith('- ') ||
            next.startsWith('> ')) {
          break;
        }
        paragraph.add(next);
        index++;
      }
      blocks.add(
        _MdBlock.text(
          _MdBlockKind.paragraph,
          _inline(paragraph.join(' '), resolveHref),
        ),
      );
    }
    return blocks;
  }

  static List<String> _splitTableRow(String line) {
    var value = line.trim();
    if (value.startsWith('|')) value = value.substring(1);
    if (value.endsWith('|')) value = value.substring(0, value.length - 1);
    return value.split('|').map((cell) => cell.trim()).toList();
  }

  static bool _isTableSeparator(List<String> cells) =>
      cells.isNotEmpty &&
      cells.every((cell) => RegExp(r'^:?-{2,}:?$').hasMatch(cell.trim()));

  static List<_MdRun> _inline(
    String text,
    String? Function(String href) resolveHref, {
    bool allowLinks = true,
  }) {
    final runs = <_MdRun>[];
    final buffer = StringBuffer();
    void flush() {
      if (buffer.isEmpty) return;
      runs.add(_MdRun(buffer.toString()));
      buffer.clear();
    }

    var index = 0;
    while (index < text.length) {
      if (allowLinks && text.codeUnitAt(index) == 0x5B) {
        final labelEnd = text.indexOf('](', index + 1);
        if (labelEnd > index) {
          final urlEnd = text.indexOf(')', labelEnd + 2);
          if (urlEnd > labelEnd) {
            final label = text.substring(index + 1, labelEnd);
            final href = resolveHref(text.substring(labelEnd + 2, urlEnd));
            flush();
            final labelRuns = _inline(label, resolveHref, allowLinks: false);
            for (final run in labelRuns) {
              runs.add(run.withLink(run.href ?? href));
            }
            index = urlEnd + 1;
            continue;
          }
        }
      }
      if (text.startsWith('**', index)) {
        final boldEnd = text.indexOf('**', index + 2);
        if (boldEnd > index) {
          flush();
          final inner = _inline(
            text.substring(index + 2, boldEnd),
            resolveHref,
            allowLinks: allowLinks,
          );
          for (final run in inner) {
            runs.add(
              _MdRun(run.text, bold: true, code: run.code, href: run.href),
            );
          }
          index = boldEnd + 2;
          continue;
        }
      }
      if (text.codeUnitAt(index) == 0x60) {
        final codeEnd = text.indexOf('`', index + 1);
        if (codeEnd > index) {
          flush();
          runs.add(_MdRun(text.substring(index + 1, codeEnd), code: true));
          index = codeEnd + 1;
          continue;
        }
      }
      buffer.write(text[index]);
      index++;
    }
    flush();
    return runs;
  }
}

class _LegalMarkdownView extends StatefulWidget {
  const _LegalMarkdownView({
    required this.data,
    required this.assetPath,
    required this.onOpenLink,
  });

  final String data;
  final String assetPath;
  final Future<void> Function(String url) onOpenLink;

  @override
  State<_LegalMarkdownView> createState() => _LegalMarkdownViewState();
}

class _LegalMarkdownViewState extends State<_LegalMarkdownView> {
  late List<_MdBlock> _blocks;
  final Map<String, TapGestureRecognizer> _recognizers = {};

  @override
  void initState() {
    super.initState();
    _parse();
  }

  @override
  void didUpdateWidget(covariant _LegalMarkdownView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.data != widget.data ||
        oldWidget.assetPath != widget.assetPath) {
      _disposeRecognizers();
      _parse();
    }
  }

  void _disposeRecognizers() {
    for (final recognizer in _recognizers.values) {
      recognizer.dispose();
    }
    _recognizers.clear();
  }

  void _parse() {
    _blocks = _LegalMarkdownParser.parse(
      widget.data,
      resolveHref: (href) => _resolveHref(href, widget.assetPath),
    );
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  String? _resolveHref(String href, String assetPath) {
    final raw = href.trim();
    if (raw.isEmpty || raw.startsWith('#')) return null;
    final uri = Uri.tryParse(raw);
    if (uri == null) return null;
    if (uri.hasScheme) {
      if (uri.scheme == 'https' && uri.host.isNotEmpty) return raw;
      return null;
    }
    final docsDir = p.posix.dirname(assetPath);
    final resolved = p.posix.normalize(p.posix.join(docsDir, raw));
    if (resolved.isEmpty ||
        resolved == '.' ||
        resolved.startsWith('../') ||
        resolved.startsWith('/')) {
      return null;
    }
    return '${SgiProvenance.repository}/blob/HEAD/$resolved';
  }

  TapGestureRecognizer _recognizerFor(String url) {
    return _recognizers.putIfAbsent(url, () {
      return TapGestureRecognizer()..onTap = () => widget.onOpenLink(url);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final baseStyle = TextStyle(
      fontSize: 13.5,
      height: 1.55,
      color: colors.onSurface,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [for (final block in _blocks) _buildBlock(block, baseStyle)],
    );
  }

  Widget _buildBlock(_MdBlock block, TextStyle baseStyle) {
    final colors = Theme.of(context).colorScheme;
    switch (block.kind) {
      case _MdBlockKind.heading1:
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _inlineText(
            block.runs,
            baseStyle.copyWith(
              fontSize: 21,
              fontWeight: FontWeight.w800,
              height: 1.25,
              letterSpacing: -0.3,
            ),
          ),
        );
      case _MdBlockKind.heading2:
        return Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 6),
          child: _inlineText(
            block.runs,
            baseStyle.copyWith(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              height: 1.3,
            ),
          ),
        );
      case _MdBlockKind.heading3:
        return Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 4),
          child: _inlineText(
            block.runs,
            baseStyle.copyWith(fontSize: 14, fontWeight: FontWeight.w700),
          ),
        );
      case _MdBlockKind.paragraph:
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _inlineText(block.runs, baseStyle),
        );
      case _MdBlockKind.bullet:
        return Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Icon(
                  Icons.circle,
                  size: 5,
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(child: _inlineText(block.runs, baseStyle)),
            ],
          ),
        );
      case _MdBlockKind.table:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final row in block.rows)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _buildTableRow(block.header, row, baseStyle),
              ),
          ],
        );
    }
  }

  Widget _buildTableRow(
    List<List<_MdRun>> header,
    List<List<_MdRun>> row,
    TextStyle baseStyle,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    if (row.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _inlineText(
            row.first,
            baseStyle.copyWith(fontSize: 13.5, fontWeight: FontWeight.w700),
          ),
          for (var column = 1; column < row.length; column++)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (column < header.length)
                    Text.rich(
                      TextSpan(
                        style: baseStyle.copyWith(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: colors.onSurfaceVariant,
                        ),
                        children: _inlineSpans(
                          header[column],
                          baseStyle.copyWith(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  _inlineText(row[column], baseStyle),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _inlineText(List<_MdRun> runs, TextStyle style) {
    return Text.rich(
      TextSpan(style: style, children: _inlineSpans(runs, style)),
    );
  }

  List<InlineSpan> _inlineSpans(List<_MdRun> runs, TextStyle baseStyle) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return [
      for (final run in runs)
        TextSpan(
          text: run.text,
          style: TextStyle(
            fontWeight: run.bold ? FontWeight.w700 : null,
            fontFamily: run.code ? 'monospace' : null,
            fontSize: run.code && baseStyle.fontSize != null
                ? baseStyle.fontSize! - 0.5
                : null,
            backgroundColor: run.code
                ? colors.surfaceContainerHighest.withValues(alpha: 0.7)
                : null,
            color: run.href != null ? colors.primary : null,
            decoration: run.href != null ? TextDecoration.underline : null,
            decorationColor: run.href != null ? colors.primary : null,
          ),
          recognizer: run.href == null ? null : _recognizerFor(run.href!),
        ),
    ];
  }
}
