// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../../config/design/app_colors.dart';
import '../../config/design/tokens.dart';
import '../../config/routes.dart';
import '../../l10n/app_localizations.dart';
import 'help_tour_dialog.dart';

/// Full help center: search, quick start, answers, an optional guided tour and
/// a direct path to the notification settings that keep reminders on time.
class HelpScreen extends StatefulWidget {
  const HelpScreen({super.key});

  @override
  State<HelpScreen> createState() => _HelpScreenState();
}

class _HelpScreenState extends State<HelpScreen> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final searching = _query.trim().isNotEmpty;
    final faqs = _faqs(
      l10n,
    ).where((faq) => _matches(faq.question, faq.answer, _query)).toList();
    final resultCount = faqs.length;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.helpTitle), centerTitle: true),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1080),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
              children: [
                _HelpHero(
                  controller: _searchController,
                  query: _query,
                  onChanged: (value) => setState(() => _query = value),
                  onSuggestion: (value) {
                    _searchController.text = value;
                    setState(() => _query = value);
                  },
                  onClear: () {
                    _searchController.clear();
                    setState(() => _query = '');
                  },
                ),
                const SizedBox(height: 20),
                if (searching) ...[
                  if (faqs.isEmpty)
                    _EmptySearch(query: _query.trim())
                  else ...[
                    _SearchSummary(query: _query.trim(), count: resultCount),
                    const SizedBox(height: 14),
                    _SectionHeading(
                      icon: Icons.question_answer_outlined,
                      title: l10n.helpFaqTitle,
                      subtitle: l10n.helpFaqSubtitle,
                    ),
                    const SizedBox(height: 10),
                    for (var i = 0; i < faqs.length; i++) ...[
                      _FaqTile(faq: faqs[i], index: i),
                      const SizedBox(height: 8),
                    ],
                  ],
                ] else ...[
                  _SectionHeading(
                    icon: Icons.rocket_launch_outlined,
                    title: l10n.helpQuickStartTitle,
                    subtitle: l10n.helpQuickStartSubtitle,
                  ),
                  const SizedBox(height: 10),
                  _QuickStart(wide: _wide(context)),
                  const SizedBox(height: 20),
                  _ActionCard(
                    icon: Icons.slideshow_rounded,
                    tint: colors.purple,
                    title: l10n.helpTourCardTitle,
                    body: l10n.helpTourCardBody,
                    action: l10n.helpTourStart,
                    filled: true,
                    onPressed: () => showHelpTour(context),
                  ),
                  const SizedBox(height: 24),
                  _ActionCard(
                    icon: Icons.notifications_active_outlined,
                    tint: colors.orange,
                    title: l10n.helpNotificationsTitle,
                    body: l10n.helpNotificationsBody,
                    action: l10n.helpNotificationsOpen,
                    filled: false,
                    onPressed: () =>
                        Navigator.pushNamed(context, AppRoutes.notifications),
                  ),
                  const SizedBox(height: 24),
                  _SectionHeading(
                    icon: Icons.question_answer_outlined,
                    title: l10n.helpFaqTitle,
                    subtitle: l10n.helpFaqSubtitle,
                  ),
                  const SizedBox(height: 10),
                  for (var i = 0; i < faqs.length; i++) ...[
                    _FaqTile(faq: faqs[i], index: i),
                    const SizedBox(height: 8),
                  ],
                ],
                const SizedBox(height: 10),
                Text(
                  'SGI · ${l10n.helpCenterTitle}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 0.3,
                    color: colors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  bool _wide(BuildContext context) => MediaQuery.sizeOf(context).width >= 760;

  bool _matches(String title, String body, String query) {
    final needle = _fold(query.trim());
    if (needle.isEmpty) return true;
    return _fold('$title $body').contains(needle);
  }

  static List<_Faq> _faqs(AppLocalizations l10n) => [
    _Faq(
      question: l10n.helpFaqNotificationsQ,
      answer: l10n.helpFaqNotificationsA,
    ),
    _Faq(question: l10n.helpFaqPermissionsQ, answer: l10n.helpFaqPermissionsA),
    _Faq(question: l10n.helpFaqDataQ, answer: l10n.helpFaqDataA),
    _Faq(question: l10n.helpFaqBackupQ, answer: l10n.helpFaqBackupA),
    _Faq(question: l10n.helpFaqOfflineQ, answer: l10n.helpFaqOfflineA),
    _Faq(question: l10n.helpFaqLicenseQ, answer: l10n.helpFaqLicenseA),
    _Faq(question: l10n.helpFaqLockQ, answer: l10n.helpFaqLockA),
    _Faq(question: l10n.helpFaqSyncQ, answer: l10n.helpFaqSyncA),
    _Faq(question: l10n.helpFaqWidgetsQ, answer: l10n.helpFaqWidgetsA),
    _Faq(question: l10n.helpFaqLegalQ, answer: l10n.helpFaqLegalA),
  ];

  static String _fold(String value) {
    const accents = {
      'á': 'a',
      'à': 'a',
      'ä': 'a',
      'â': 'a',
      'é': 'e',
      'è': 'e',
      'ë': 'e',
      'ê': 'e',
      'í': 'i',
      'ì': 'i',
      'ï': 'i',
      'î': 'i',
      'ó': 'o',
      'ò': 'o',
      'ö': 'o',
      'ô': 'o',
      'ú': 'u',
      'ù': 'u',
      'ü': 'u',
      'û': 'u',
      'ñ': 'n',
      'ç': 'c',
    };
    final buffer = StringBuffer();
    for (final char in value.toLowerCase().split('')) {
      buffer.write(accents[char] ?? char);
    }
    return buffer.toString();
  }
}

class _Faq {
  final String question;
  final String answer;

  const _Faq({required this.question, required this.answer});
}

class _HelpHero extends StatelessWidget {
  final TextEditingController controller;
  final String query;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSuggestion;
  final VoidCallback onClear;

  const _HelpHero({
    required this.controller,
    required this.query,
    required this.onChanged,
    required this.onSuggestion,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            colors.accent.withValues(alpha: 0.17),
            colors.blue.withValues(alpha: 0.08),
            colors.card,
          ],
          stops: const [0, 0.55, 1],
        ),
        borderRadius: BorderRadius.circular(BrainRadius.scale(24)),
        border: Border.all(color: colors.accent.withValues(alpha: 0.22)),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -30,
            right: -6,
            child: Icon(
              Icons.help_outline_rounded,
              size: 150,
              color: colors.accent.withValues(alpha: 0.06),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: colors.accent.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(
                          BrainRadius.scale(12),
                        ),
                        border: Border.all(
                          color: colors.accent.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Icon(
                        Icons.support_agent_rounded,
                        size: 22,
                        color: colors.accentText,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      l10n.helpCenterTitle,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                        color: colors.accentText,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.helpCenterTitle,
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    height: 1.12,
                    letterSpacing: -0.5,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  l10n.helpCenterSubtitle,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color: colors.textSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  selectAllOnFocus: false,
                  key: const Key('help-search'),
                  controller: controller,
                  onChanged: onChanged,
                  textInputAction: TextInputAction.search,
                  style: TextStyle(fontSize: 13.5, color: colors.textPrimary),
                  decoration: InputDecoration(
                    hintText: l10n.helpSearchHint,
                    hintStyle: TextStyle(
                      fontSize: 13.5,
                      color: colors.textTertiary,
                    ),
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      size: 20,
                      color: colors.textTertiary,
                    ),
                    suffixIcon: query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: l10n.close,
                            icon: Icon(
                              Icons.close_rounded,
                              size: 19,
                              color: colors.textTertiary,
                            ),
                            onPressed: onClear,
                          ),
                    filled: true,
                    fillColor: colors.surface.withValues(alpha: 0.72),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 13,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: colors.hairline),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: colors.hairline),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: colors.accent.withValues(alpha: 0.55),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 9),
                Row(
                  children: [
                    Icon(
                      Icons.filter_alt_outlined,
                      size: 13,
                      color: colors.textTertiary,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      l10n.helpSearchOnly,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: colors.textTertiary,
                      ),
                    ),
                  ],
                ),
                if (query.isEmpty) ...[
                  const SizedBox(height: 9),
                  Text(
                    l10n.helpSearchSuggestions,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.2,
                      color: colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _SuggestionChip(
                        id: 'reminders',
                        label: l10n.helpSearchSuggestionReminders,
                        onTap: onSuggestion,
                      ),
                      _SuggestionChip(
                        id: 'backup',
                        label: l10n.helpSearchSuggestionBackup,
                        onTap: onSuggestion,
                      ),
                      _SuggestionChip(
                        id: 'lock',
                        label: l10n.helpSearchSuggestionLock,
                        onTap: onSuggestion,
                      ),
                      _SuggestionChip(
                        id: 'permissions',
                        label: l10n.helpSearchSuggestionPermissions,
                        onTap: onSuggestion,
                      ),
                      _SuggestionChip(
                        id: 'offline',
                        label: l10n.helpSearchSuggestionOffline,
                        onTap: onSuggestion,
                      ),
                      _SuggestionChip(
                        id: 'sync',
                        label: l10n.helpSearchSuggestionSync,
                        onTap: onSuggestion,
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SuggestionChip extends StatelessWidget {
  final String id;
  final String label;
  final ValueChanged<String> onTap;

  const _SuggestionChip({
    required this.id,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Material(
      color: colors.surface.withValues(alpha: 0.6),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        key: Key('help-suggestion-$id'),
        borderRadius: BorderRadius.circular(20),
        onTap: () => onTap(label),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: colors.hairline),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.search_rounded, size: 12, color: colors.textTertiary),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: colors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _SectionHeading({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: colors.accent.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon, size: 17, color: colors.accentText),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.1,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.35,
                  color: colors.textTertiary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _QuickStart extends StatelessWidget {
  final bool wide;

  const _QuickStart({required this.wide});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final cards = [
      _QuickStep(
        number: '1',
        icon: Icons.add_circle_outline_rounded,
        color: colors.blue,
        title: l10n.helpQuickStart1Title,
        body: l10n.helpQuickCapture,
      ),
      _QuickStep(
        number: '2',
        icon: Icons.account_tree_outlined,
        color: colors.purple,
        title: l10n.helpQuickStart2Title,
        body: l10n.helpQuickStart2Body,
      ),
      _QuickStep(
        number: '3',
        icon: Icons.insights_rounded,
        color: colors.green,
        title: l10n.helpQuickStart3Title,
        body: l10n.helpQuickStart3Body,
      ),
    ];
    if (!wide) {
      return Column(
        children: [
          for (var i = 0; i < cards.length; i++) ...[
            cards[i],
            if (i < cards.length - 1) const SizedBox(height: 8),
          ],
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < cards.length; i++) ...[
          Expanded(child: cards[i]),
          if (i < cards.length - 1) const SizedBox(width: 8),
        ],
      ],
    );
  }
}

class _QuickStep extends StatelessWidget {
  final String number;
  final IconData icon;
  final Color color;
  final String title;
  final String body;

  const _QuickStep({
    required this.number,
    required this.icon,
    required this.color,
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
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
              Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Text(
                  number,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: colors.readableText(color),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Icon(icon, size: 17, color: color),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            body,
            style: TextStyle(
              fontSize: 11.5,
              height: 1.4,
              color: colors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _FaqTile extends StatelessWidget {
  final _Faq faq;
  final int index;

  const _FaqTile({required this.faq, required this.index});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(BrainRadius.scale(16)),
        border: Border.all(color: colors.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            key: Key('help-faq-$index'),
            tilePadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 2,
            ),
            childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            iconColor: colors.accentText,
            collapsedIconColor: colors.textTertiary,
            title: Text(
              faq.question,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                height: 1.35,
                color: colors.textPrimary,
              ),
            ),
            children: [
              Text(
                faq.answer,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.55,
                  color: colors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  final IconData icon;
  final Color tint;
  final String title;
  final String body;
  final String action;
  final bool filled;
  final VoidCallback onPressed;

  const _ActionCard({
    required this.icon,
    required this.tint,
    required this.title,
    required this.body,
    required this.action,
    required this.filled,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final button = filled
        ? FilledButton.icon(
            onPressed: onPressed,
            icon: const Icon(Icons.play_arrow_rounded, size: 18),
            label: Text(action),
          )
        : OutlinedButton.icon(
            onPressed: onPressed,
            icon: const Icon(Icons.arrow_forward_rounded, size: 17),
            label: Text(action),
          );
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [tint.withValues(alpha: 0.13), colors.card],
        ),
        borderRadius: BorderRadius.circular(BrainRadius.scale(18)),
        border: Border.all(color: tint.withValues(alpha: 0.22)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final copy = Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 20, color: tint),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      body,
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.45,
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
          if (constraints.maxWidth < 560) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [copy, const SizedBox(height: 12), button],
            );
          }
          return Row(
            children: [
              Expanded(child: copy),
              const SizedBox(width: 16),
              button,
            ],
          );
        },
      ),
    );
  }
}

class _SearchSummary extends StatelessWidget {
  final String query;
  final int count;

  const _SearchSummary({required this.query, required this.count});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        Icon(Icons.manage_search_rounded, size: 17, color: colors.accentText),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            l10n.helpSearchResults(count),
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: colors.textSecondary,
            ),
          ),
        ),
        Flexible(
          child: Text(
            '“$query”',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontStyle: FontStyle.italic,
              color: colors.textTertiary,
            ),
          ),
        ),
      ],
    );
  }
}

class _EmptySearch extends StatelessWidget {
  final String query;

  const _EmptySearch({required this.query});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(BrainRadius.scale(18)),
        border: Border.all(color: colors.hairline),
      ),
      child: Column(
        children: [
          Icon(Icons.search_off_rounded, size: 34, color: colors.textTertiary),
          const SizedBox(height: 10),
          Text(
            l10n.helpSearchEmpty(query),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.5,
              color: colors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
