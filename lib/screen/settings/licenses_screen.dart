// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../config/design/app_colors.dart';
import '../../config/design/tokens.dart';
import '../../config/routes.dart';
import '../../core/license_catalog.dart';
import '../../l10n/app_localizations.dart';
import '../../utils/notification_service_v2.dart';
import '../../widgets/search_field.dart';
import '../../widgets/settings/settings.dart';

/// Browsable list of every third-party package and bundled font license.
class LicensesScreen extends StatefulWidget {
  const LicensesScreen({super.key});

  @override
  State<LicensesScreen> createState() => _LicensesScreenState();
}

class _LicensesScreenState extends State<LicensesScreen> {
  late Future<LicenseCatalog> _catalog;
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    _catalog = LicenseCatalog.load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _reload() {
    setState(() => _catalog = LicenseCatalog.load());
  }

  void _onQueryChanged(String value) {
    setState(() => _query = value);
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
  }

  void _clearSearch() {
    _searchController.clear();
    _onQueryChanged('');
  }

  void _openComponent(LicenseComponent component) {
    HapticFeedback.selectionClick();
    Navigator.of(
      context,
    ).pushNamed(AppRoutes.licenseDetail, arguments: component);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.openSourceLicenses)),
      body: SafeArea(
        child: FutureBuilder<LicenseCatalog>(
          future: _catalog,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const _LicensesLoading();
            }
            if (snapshot.hasError || snapshot.data == null) {
              return AppSearchEmptyState(
                icon: Icons.error_outline_rounded,
                title: l10n.licensesLoadFailed,
                message: l10n.licensesLoadFailedHint,
                actionLabel: l10n.retry,
                actionIcon: Icons.refresh_rounded,
                onAction: _reload,
              );
            }
            return _buildLoaded(context, snapshot.data!);
          },
        ),
      ),
    );
  }

  Widget _buildLoaded(BuildContext context, LicenseCatalog catalog) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final query = _query.trim();
    final entries = _buildEntries(context, catalog, l10n, query);
    final emptySearch = query.isNotEmpty && entries.isEmpty;

    final Widget content;
    if (emptySearch) {
      content = AppSearchEmptyState(
        icon: Icons.search_off_rounded,
        title: l10n.noResults,
        message: l10n.licensesSearchEmptyMessage(query),
        actionLabel: l10n.clearSearch,
        actionIcon: Icons.close_rounded,
        onAction: _clearSearch,
      );
    } else {
      content = ListView.builder(
        controller: _scrollController,
        padding: const EdgeInsets.only(bottom: 36),
        itemCount: entries.length,
        itemBuilder: (context, index) =>
            _buildEntry(context, entries[index], l10n),
      );
    }

    return Column(
      children: [
        Container(
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: colors.hairline)),
          ),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: AppSearchField(
            controller: _searchController,
            hintText: l10n.licensesSearchHint,
            onChanged: _onQueryChanged,
          ),
        ),
        Expanded(child: content),
      ],
    );
  }

  List<_ListEntry> _buildEntries(
    BuildContext context,
    LicenseCatalog catalog,
    AppLocalizations l10n,
    String query,
  ) {
    if (query.isNotEmpty) {
      final matches = _matchingComponents(catalog, l10n, query);
      if (matches.isEmpty) return const [];
      return [
        _ResultCountEntry(count: matches.length),
        _GroupEntry(components: matches),
      ];
    }

    final entries = <_ListEntry>[];
    final hasContent = catalog.fonts != null || catalog.packages.isNotEmpty;
    if (hasContent) {
      entries.add(
        _SummaryEntry(
          packageCount: catalog.packages.length,
          fontCount: catalog.fonts?.fontFamilies.length ?? 0,
        ),
      );
      final fonts = catalog.fonts;
      if (fonts != null) {
        entries.add(
          _SectionEntry(
            title: l10n.licensesFontsSection,
            subtitle: l10n.licensesFontsSectionSubtitle,
          ),
        );
        entries.add(_GroupEntry(components: [fonts]));
      }
      if (catalog.packages.isNotEmpty) {
        entries.add(
          _SectionEntry(
            title: l10n.licensesPackagesSection,
            subtitle: l10n.licensesPackagesSectionSubtitle,
          ),
        );
        final groups = <String, List<LicenseComponent>>{};
        for (final component in catalog.packages) {
          groups
              .putIfAbsent(_letterFor(component.name), () => [])
              .add(component);
        }
        final letters = groups.keys.toList()
          ..sort((a, b) {
            if (a == '#') return -1;
            if (b == '#') return 1;
            return a.compareTo(b);
          });
        for (final letter in letters) {
          entries.add(_GroupEntry(letter: letter, components: groups[letter]!));
        }
      }
    }
    entries.add(const _NoteEntry());
    return entries;
  }

  List<LicenseComponent> _matchingComponents(
    LicenseCatalog catalog,
    AppLocalizations l10n,
    String query,
  ) {
    final lowered = query.toLowerCase();
    final matches = <LicenseComponent>[];
    final fonts = catalog.fonts;
    if (fonts != null && _matches(fonts, l10n, lowered)) matches.add(fonts);
    for (final component in catalog.packages) {
      if (_matches(component, l10n, lowered)) matches.add(component);
    }
    return matches;
  }

  bool _matches(
    LicenseComponent component,
    AppLocalizations l10n,
    String query,
  ) {
    if (component.name.toLowerCase().contains(query)) return true;
    if (component.types.any((type) => type.toLowerCase().contains(query))) {
      return true;
    }
    if (component.isFonts) {
      if (l10n.licensesFontsTitle.toLowerCase().contains(query)) return true;
      if (component.fontFamilies.any(
        (family) => family.toLowerCase().contains(query),
      )) {
        return true;
      }
    }
    return false;
  }

  Widget _buildEntry(
    BuildContext context,
    _ListEntry entry,
    AppLocalizations l10n,
  ) {
    final colors = BrainColors.of(context);
    return switch (entry) {
      _SummaryEntry(:final packageCount, :final fontCount) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
        child: Text(
          fontCount > 0
              ? '${l10n.licensesPackagesCount(packageCount)} · ${l10n.licensesFontsCount(fontCount)}'
              : l10n.licensesPackagesCount(packageCount),
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
            color: colors.textTertiary,
          ),
        ),
      ),
      _SectionEntry(:final title, :final subtitle) => SettingsSectionHeader(
        title: title,
        subtitle: subtitle,
      ),
      _ResultCountEntry(:final count) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
        child: Text(
          l10n.licensesResultCount(count),
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
            color: colors.textTertiary,
          ),
        ),
      ),
      _GroupEntry(:final letter, :final components) => _groupWidget(
        letter,
        components,
      ),
      _NoteEntry() => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: SettingsNote(
          text: l10n.licensesFooterNote,
          icon: Icons.offline_pin_outlined,
        ),
      ),
    };
  }

  Widget _groupWidget(String? letter, List<LicenseComponent> components) {
    final card = _ComponentCard(components: components, onTap: _openComponent);
    if (letter == null) return card;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _LetterHeader(letter: letter),
        card,
      ],
    );
  }
}

sealed class _ListEntry {
  const _ListEntry();
}

class _SummaryEntry extends _ListEntry {
  final int packageCount;
  final int fontCount;
  const _SummaryEntry({required this.packageCount, required this.fontCount});
}

class _SectionEntry extends _ListEntry {
  final String title;
  final String subtitle;
  const _SectionEntry({required this.title, required this.subtitle});
}

class _ResultCountEntry extends _ListEntry {
  final int count;
  const _ResultCountEntry({required this.count});
}

class _GroupEntry extends _ListEntry {
  final String? letter;
  final List<LicenseComponent> components;
  const _GroupEntry({this.letter, required this.components});
}

class _NoteEntry extends _ListEntry {
  const _NoteEntry();
}

String _letterFor(String name) {
  if (name.isEmpty) return '#';
  final first = name[0].toUpperCase();
  return RegExp(r'^[A-Z]$').hasMatch(first) ? first : '#';
}

String _initialFor(String name) {
  if (name.isEmpty) return '?';
  return name[0].toUpperCase();
}

String _componentSubtitle(AppLocalizations l10n, LicenseComponent component) {
  if (component.isFonts) return component.fontFamilies.join(' · ');
  final documents = component.documents;
  if (documents.length == 1) {
    return documents.first.type ?? l10n.licensesOtherType;
  }
  final types = component.types;
  final count = l10n.licensesEntriesCount(documents.length);
  return types.length == 1 ? '$count · ${types.first}' : count;
}

class _LicensesLoading extends StatelessWidget {
  const _LicensesLoading();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 34,
            height: 34,
            child: CircularProgressIndicator(
              strokeWidth: 2.6,
              color: colors.accent,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            l10n.loading,
            style: TextStyle(fontSize: 12.5, color: colors.textTertiary),
          ),
        ],
      ),
    );
  }
}

class _LetterHeader extends StatelessWidget {
  final String letter;

  const _LetterHeader({required this.letter});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
      child: Row(
        children: [
          Text(
            letter,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.4,
              color: colors.textTertiary,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: Container(height: 1, color: colors.hairline)),
        ],
      ),
    );
  }
}

class _ComponentCard extends StatelessWidget {
  final List<LicenseComponent> components;
  final ValueChanged<LicenseComponent> onTap;

  const _ComponentCard({required this.components, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
      child: Material(
        color: colors.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(BrainRadius.scale(16)),
          side: BorderSide(color: colors.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            for (var i = 0; i < components.length; i++) ...[
              if (i > 0)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Divider(height: 1, color: colors.hairline),
                ),
              _ComponentRow(
                component: components[i],
                onTap: () => onTap(components[i]),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ComponentRow extends StatelessWidget {
  final LicenseComponent component;
  final VoidCallback onTap;

  const _ComponentRow({required this.component, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final title = component.isFonts ? l10n.licensesFontsTitle : component.name;
    final subtitle = _componentSubtitle(l10n, component);
    final content = Padding(
      padding: const EdgeInsets.fromLTRB(16, 11, 12, 11),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.surfaceVariant,
              borderRadius: BorderRadius.circular(BrainRadius.scale(10)),
              border: Border.all(color: colors.hairline),
            ),
            child: component.isFonts
                ? Icon(
                    Icons.font_download_outlined,
                    size: 18,
                    color: colors.textSecondary,
                  )
                : Text(
                    _initialFor(component.name),
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: colors.textSecondary,
                    ),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.3,
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: colors.textTertiary,
          ),
        ],
      ),
    );
    return Semantics(
      button: true,
      label: title,
      child: InkWell(onTap: onTap, child: content),
    );
  }
}

class _LicenseTypeBadge extends StatelessWidget {
  final String type;
  final bool dense;

  const _LicenseTypeBadge({required this.type, this.dense = false});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      padding: dense
          ? const EdgeInsets.symmetric(horizontal: 8, vertical: 4)
          : const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: colors.surfaceVariant,
        borderRadius: BorderRadius.circular(dense ? 8 : 9),
        border: Border.all(color: colors.hairline),
      ),
      child: Text(
        type,
        style: TextStyle(
          fontSize: dense ? 10.5 : 11.5,
          fontWeight: FontWeight.w600,
          color: colors.textSecondary,
        ),
      ),
    );
  }
}

class _CountBadge extends StatelessWidget {
  final String label;

  const _CountBadge({required this.label});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: colors.surfaceVariant,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: colors.hairline),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: colors.textSecondary,
        ),
      ),
    );
  }
}

/// Detail view for one package or the bundled fonts.
class LicenseDetailScreen extends StatefulWidget {
  final LicenseComponent component;

  const LicenseDetailScreen({super.key, required this.component});

  @override
  State<LicenseDetailScreen> createState() => _LicenseDetailScreenState();
}

class _LicenseDetailScreenState extends State<LicenseDetailScreen> {
  Future<void> _copyAll() async {
    final l10n = AppLocalizations.of(context);
    final component = widget.component;
    final title = component.isFonts ? l10n.licensesFontsTitle : component.name;
    final header = component.isFonts
        ? '$title (${component.fontFamilies.join(', ')})'
        : title;
    final text =
        '$header\n\n${component.documents.map((d) => d.plainText).join('\n\n')}';
    unawaited(HapticFeedback.lightImpact());
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    showSuccessNotification(l10n.contentCopiedToClipboard);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final component = widget.component;
    final title = component.isFonts ? l10n.licensesFontsTitle : component.name;
    final documents = component.documents;
    return Scaffold(
      appBar: AppBar(
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        backgroundColor: Colors.transparent,
      ),
      body: SafeArea(
        top: false,
        child: SelectionArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final horizontal = constraints.maxWidth > 792
                  ? (constraints.maxWidth - 760) / 2
                  : 16.0;
              return ListView.builder(
                padding: EdgeInsets.fromLTRB(horizontal, 8, horizontal, 40),
                itemCount: documents.length + 3,
                itemBuilder: (context, index) {
                  if (index == 0) return _DetailHeader(component: component);
                  if (index == 1) {
                    return Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: _CopyLicensesButton(
                        onPressed: () => unawaited(_copyAll()),
                      ),
                    );
                  }
                  if (index == 2) {
                    return _LicenseTextHeader(count: documents.length);
                  }
                  final documentIndex = index - 3;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _LicenseDocumentCard(
                      document: documents[documentIndex],
                      index: documents.length > 1 ? documentIndex + 1 : null,
                    ),
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

class _DetailHeader extends StatelessWidget {
  final LicenseComponent component;

  const _DetailHeader({required this.component});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final title = component.isFonts ? l10n.licensesFontsTitle : component.name;
    final subtitle = component.isFonts
        ? component.fontFamilies.join(' · ')
        : l10n.licensesEntriesCount(component.documents.length);
    final types = component.types;
    final shown = types.take(4).toList(growable: false);
    final hidden = types.length - shown.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.surfaceVariant,
                  borderRadius: BorderRadius.circular(BrainRadius.scale(12)),
                  border: Border.all(color: colors.hairline),
                ),
                child: component.isFonts
                    ? Icon(
                        Icons.font_download_outlined,
                        size: 20,
                        color: colors.textSecondary,
                      )
                    : Text(
                        _initialFor(component.name),
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: colors.textSecondary,
                        ),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                        letterSpacing: -0.3,
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.4,
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (shown.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final type in shown) _LicenseTypeBadge(type: type),
                  if (hidden > 0) _CountBadge(label: '+$hidden'),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _CopyLicensesButton extends StatelessWidget {
  final VoidCallback onPressed;

  const _CopyLicensesButton({required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: const Icon(Icons.copy_all_rounded, size: 18),
        label: Text(l10n.licensesCopyAll),
        style: OutlinedButton.styleFrom(
          foregroundColor: colors.accentText,
          side: BorderSide(color: colors.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(BrainRadius.scale(12)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _LicenseTextHeader extends StatelessWidget {
  final int count;

  const _LicenseTextHeader({required this.count});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.licensesTextSection.toUpperCase(),
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.4,
                    color: colors.textTertiary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  l10n.licensesTextSectionSubtitle,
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
            '$count',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: colors.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}

class _LicenseDocumentCard extends StatelessWidget {
  final LicenseDocument document;
  final int? index;

  const _LicenseDocumentCard({required this.document, this.index});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final paragraphs = document.paragraphs;
    final hasHeader = index != null || document.type != null;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(BrainRadius.scale(16)),
        border: Border.all(color: colors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hasHeader)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  if (index != null)
                    Text(
                      index!.toString().padLeft(2, '0'),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: colors.textTertiary,
                      ),
                    ),
                  if (index != null && document.type != null)
                    const SizedBox(width: 8),
                  if (document.type != null)
                    _LicenseTypeBadge(type: document.type!, dense: true),
                ],
              ),
            ),
          for (var i = 0; i < paragraphs.length; i++)
            _LicenseParagraphView(paragraph: paragraphs[i], isFirst: i == 0),
        ],
      ),
    );
  }
}

class _LicenseParagraphView extends StatelessWidget {
  static final RegExp _headingPrefix = RegExp(r'^#{1,6}\s+');

  final LicenseParagraph paragraph;
  final bool isFirst;

  const _LicenseParagraphView({required this.paragraph, required this.isFirst});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    var text = paragraph.text.trim();
    if (text.isEmpty) return const SizedBox.shrink();
    var heading = paragraph.indent == LicenseParagraph.centeredIndent;
    final prefix = _headingPrefix.firstMatch(text);
    if (prefix != null) {
      text = text.substring(prefix.end).trim();
      if (text.isEmpty) return const SizedBox.shrink();
      heading = true;
    }
    final lower = text.toLowerCase();
    final isBanner =
        text.length <= 48 &&
        text == text.toUpperCase() &&
        RegExp(r'[A-Z]').hasMatch(text) &&
        !lower.contains('copyright');
    if (!heading &&
        (isBanner ||
            text.startsWith('SIL OPEN FONT LICENSE') ||
            (isFirst &&
                text.length <= 72 &&
                !lower.contains('copyright') &&
                !text.endsWith('.')))) {
      heading = true;
    }
    final centered = paragraph.indent == LicenseParagraph.centeredIndent;
    final indent = paragraph.indent <= 0
        ? 0.0
        : (paragraph.indent >= 3 ? 30.0 : paragraph.indent * 10.0);
    final style = heading
        ? TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            height: 1.35,
            letterSpacing: -0.1,
            color: colors.textPrimary,
          )
        : TextStyle(fontSize: 12.5, height: 1.6, color: colors.textSecondary);
    return Padding(
      padding: EdgeInsets.only(
        left: indent,
        top: heading ? 2 : 0,
        bottom: heading ? 8 : 9,
      ),
      child: Text(
        text,
        textAlign: centered ? TextAlign.center : TextAlign.start,
        style: style,
      ),
    );
  }
}
