// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/design/app_colors.dart';
import '../config/design/tokens.dart';
import '../l10n/app_localizations.dart';
import '../providers/settings_provider.dart';

/// All localized "Did you know...?" messages for [tabId]. Every section has a
/// pool of tips; the banner shows the first one by default and lets the user
/// cycle through the rest without dismissing the section.
List<String> sectionTips(AppLocalizations l10n, String tabId) {
  switch (tabId) {
    case 'dashboard':
      return [
        l10n.tipDashboard,
        l10n.tipDashboard2,
        l10n.tipDashboard3,
        l10n.tipDashboard4,
        l10n.tipDashboard5,
        l10n.tipDashboard6,
        l10n.tipDashboard7,
        l10n.tipDashboard8,
        l10n.tipDashboard9,
        l10n.tipDashboard10,
        l10n.tipDashboard11,
        l10n.tipDashboard12,
      ];
    case 'calendar':
      return [
        l10n.tipCalendar,
        l10n.tipCalendar2,
        l10n.tipCalendar3,
        l10n.tipCalendar4,
        l10n.tipCalendar5,
        l10n.tipCalendar6,
        l10n.tipCalendar7,
        l10n.tipCalendar8,
        l10n.tipCalendar9,
        l10n.tipCalendar10,
        l10n.tipCalendar11,
        l10n.tipCalendar12,
      ];
    case 'tasks':
      return [
        l10n.tipTasks,
        l10n.tipTasks2,
        l10n.tipTasks3,
        l10n.tipTasks4,
        l10n.tipTasks5,
        l10n.tipTasks6,
        l10n.tipTasks7,
        l10n.tipTasks8,
        l10n.tipTasks9,
        l10n.tipTasks10,
        l10n.tipTasks11,
        l10n.tipTasks12,
      ];
    case 'projects':
      return [
        l10n.tipProjects,
        l10n.tipProjects2,
        l10n.tipProjects3,
        l10n.tipProjects4,
        l10n.tipProjects5,
        l10n.tipProjects6,
        l10n.tipProjects7,
        l10n.tipProjects8,
        l10n.tipProjects9,
        l10n.tipProjects10,
        l10n.tipProjects11,
        l10n.tipProjects12,
      ];
    case 'goals':
      return [
        l10n.tipGoals,
        l10n.tipGoals2,
        l10n.tipGoals3,
        l10n.tipGoals4,
        l10n.tipGoals5,
        l10n.tipGoals6,
        l10n.tipGoals7,
        l10n.tipGoals8,
        l10n.tipGoals9,
        l10n.tipGoals10,
        l10n.tipGoals11,
        l10n.tipGoals12,
      ];
    case 'notes':
      return [
        l10n.tipNotes,
        l10n.tipNotes2,
        l10n.tipNotes3,
        l10n.tipNotes4,
        l10n.tipNotes5,
        l10n.tipNotes6,
        l10n.tipNotes7,
        l10n.tipNotes8,
        l10n.tipNotes9,
        l10n.tipNotes10,
        l10n.tipNotes11,
        l10n.tipNotes12,
      ];
    case 'diary':
      return [
        l10n.tipDiary,
        l10n.tipDiary2,
        l10n.tipDiary3,
        l10n.tipDiary4,
        l10n.tipDiary5,
        l10n.tipDiary6,
        l10n.tipDiary7,
        l10n.tipDiary8,
        l10n.tipDiary9,
        l10n.tipDiary10,
        l10n.tipDiary11,
        l10n.tipDiary12,
      ];
    case 'finance':
      return [
        l10n.tipFinance,
        l10n.tipFinance2,
        l10n.tipFinance3,
        l10n.tipFinance4,
        l10n.tipFinance5,
        l10n.tipFinance6,
        l10n.tipFinance7,
        l10n.tipFinance8,
        l10n.tipFinance9,
        l10n.tipFinance10,
        l10n.tipFinance11,
        l10n.tipFinance12,
      ];
    case 'trips':
      return [
        l10n.tipTrips,
        l10n.tipTrips2,
        l10n.tipTrips3,
        l10n.tipTrips4,
        l10n.tipTrips5,
        l10n.tipTrips6,
        l10n.tipTrips7,
        l10n.tipTrips8,
        l10n.tipTrips9,
        l10n.tipTrips10,
        l10n.tipTrips11,
        l10n.tipTrips12,
      ];
    case 'parking':
      return [
        l10n.tipParking,
        l10n.tipParking2,
        l10n.tipParking3,
        l10n.tipParking4,
        l10n.tipParking5,
        l10n.tipParking6,
        l10n.tipParking7,
        l10n.tipParking8,
        l10n.tipParking9,
        l10n.tipParking10,
        l10n.tipParking11,
        l10n.tipParking12,
      ];
    case 'media':
      return [
        l10n.tipMedia,
        l10n.tipMedia2,
        l10n.tipMedia3,
        l10n.tipMedia4,
        l10n.tipMedia5,
        l10n.tipMedia6,
        l10n.tipMedia7,
        l10n.tipMedia8,
        l10n.tipMedia9,
        l10n.tipMedia10,
        l10n.tipMedia11,
        l10n.tipMedia12,
      ];
    case 'games':
      return [
        l10n.tipGames,
        l10n.tipGames2,
        l10n.tipGames3,
        l10n.tipGames4,
        l10n.tipGames5,
        l10n.tipGames6,
        l10n.tipGames7,
        l10n.tipGames8,
        l10n.tipGames9,
        l10n.tipGames10,
        l10n.tipGames11,
        l10n.tipGames12,
      ];
    case 'books':
      return [
        l10n.tipBooks,
        l10n.tipBooks2,
        l10n.tipBooks3,
        l10n.tipBooks4,
        l10n.tipBooks5,
        l10n.tipBooks6,
        l10n.tipBooks7,
        l10n.tipBooks8,
        l10n.tipBooks9,
        l10n.tipBooks10,
        l10n.tipBooks11,
        l10n.tipBooks12,
      ];
    case 'medications':
      return [
        l10n.tipMedications,
        l10n.tipMedications2,
        l10n.tipMedications3,
        l10n.tipMedications4,
        l10n.tipMedications5,
        l10n.tipMedications6,
        l10n.tipMedications7,
        l10n.tipMedications8,
        l10n.tipMedications9,
        l10n.tipMedications10,
        l10n.tipMedications11,
        l10n.tipMedications12,
      ];
    case 'gym':
      return [
        l10n.tipGym,
        l10n.tipGym2,
        l10n.tipGym3,
        l10n.tipGym4,
        l10n.tipGym5,
        l10n.tipGym6,
        l10n.tipGym7,
        l10n.tipGym8,
        l10n.tipGym9,
        l10n.tipGym10,
        l10n.tipGym11,
        l10n.tipGym12,
      ];
    default:
      return const [];
  }
}

/// Returns the localized "Did you know...?" message for [tabId], or null when
/// the section has no tip.
String? sectionTipMessage(AppLocalizations l10n, String tabId) {
  final tips = sectionTips(l10n, tabId);
  return tips.isEmpty ? null : tips.first;
}

/// Informational tour banner shown once per section to help new users learn
/// what each module does. Dismissing it persists the section as seen; the
/// "another tip" action cycles through the rest of the section's tips.
class SectionTipBanner extends StatefulWidget {
  final String screenId;

  /// Outer spacing around the card. Screens whose column already applies the
  /// page padding can pass zero horizontal insets to keep the banner aligned
  /// with the content below it.
  final EdgeInsetsGeometry padding;

  const SectionTipBanner({
    super.key,
    required this.screenId,
    this.padding = const EdgeInsets.fromLTRB(16, 8, 16, 4),
  });

  @override
  State<SectionTipBanner> createState() => _SectionTipBannerState();
}

class _SectionTipBannerState extends State<SectionTipBanner> {
  int _tipIndex = 0;

  @override
  void didUpdateWidget(covariant SectionTipBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.screenId != widget.screenId) _tipIndex = 0;
  }

  void _nextTip(int total) {
    if (total <= 1) return;
    setState(() => _tipIndex = (_tipIndex + 1) % total);
  }

  SettingsProvider? _watchSettings(BuildContext context) {
    try {
      return Provider.of<SettingsProvider>(context, listen: true);
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tips = sectionTips(l10n, widget.screenId);
    if (tips.isEmpty) return const SizedBox.shrink();
    final index = _tipIndex.clamp(0, tips.length - 1);
    final message = tips[index];
    final settings = _watchSettings(context);
    if (settings == null) return const SizedBox.shrink();
    if (settings.seenSectionTips.contains(widget.screenId)) {
      return const SizedBox.shrink();
    }

    final colors = BrainColors.of(context);
    final accent = colors.accentText;
    final animate = !MediaQuery.of(context).disableAnimations;
    final transition = animate ? BrainAnimation.fast : Duration.zero;
    final compactButtonStyle = TextButton.styleFrom(
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      minimumSize: const Size(0, 30),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      textStyle: (Theme.of(context).textTheme.labelLarge ?? const TextStyle())
          .copyWith(fontSize: 12, fontWeight: FontWeight.w600),
    );
    final dismissButton = TextButton(
      onPressed: () => unawaited(settings.markSectionTipSeen(widget.screenId)),
      style: compactButtonStyle,
      child: Text(l10n.sectionTipDismiss),
    );
    return Padding(
      key: ValueKey<String>('section-tip-${widget.screenId}'),
      padding: widget.padding,
      child: Semantics(
        container: true,
        label: '${l10n.sectionTipTitle} $message',
        child: Material(
          color: Color.alphaBlend(
            colors.accent.withValues(alpha: 0.08),
            colors.card,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: colors.accent.withValues(alpha: 0.24)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 8, 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(
                    Icons.auto_awesome_rounded,
                    size: 16,
                    color: accent,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              l10n.sectionTipTitle,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.1,
                                color: accent,
                              ),
                            ),
                          ),
                          if (tips.length > 1)
                            AnimatedSwitcher(
                              duration: transition,
                              child: Text(
                                '${index + 1}/${tips.length}',
                                key: ValueKey<String>('tip-count-$index'),
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: colors.textTertiary,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      AnimatedSize(
                        duration: transition,
                        curve: Curves.easeOutCubic,
                        alignment: Alignment.topCenter,
                        child: AnimatedSwitcher(
                          duration: transition,
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeInCubic,
                          layoutBuilder: (current, previous) => Stack(
                            alignment: AlignmentDirectional.topStart,
                            children: [
                              ...previous,
                              ?current,
                            ],
                          ),
                          transitionBuilder: (child, animation) {
                            final offset = Tween<Offset>(
                              begin: const Offset(0, 0.04),
                              end: Offset.zero,
                            ).animate(animation);
                            return FadeTransition(
                              opacity: animation,
                              child: SlideTransition(
                                position: offset,
                                child: child,
                              ),
                            );
                          },
                          child: Text(
                            message,
                            key: ValueKey<String>(
                              'section-tip-message-${widget.screenId}-$index',
                            ),
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.32,
                              color: colors.textPrimary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Wrap(
                        alignment: WrapAlignment.end,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (tips.length > 1)
                            TextButton.icon(
                              key: ValueKey<String>(
                                'section-tip-next-${widget.screenId}',
                              ),
                              onPressed: () => _nextTip(tips.length),
                              style: compactButtonStyle,
                              icon: const Icon(Icons.refresh_rounded, size: 14),
                              label: Text(l10n.sectionTipAnother),
                            ),
                          dismissButton,
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
