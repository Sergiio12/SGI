// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../../config/design/app_colors.dart';
import '../../config/design/tokens.dart';
import '../../config/navigation_tabs.dart';
import '../../l10n/app_localizations.dart';

/// Opens the guided tour as a full-screen slide deck.
Future<void> showHelpTour(BuildContext context) => showDialog<void>(
  context: context,
  barrierColor: Colors.black.withValues(alpha: 0.72),
  builder: (dialogContext) {
    final base = Theme.of(dialogContext);
    final colors = BrainColors.of(dialogContext);
    final scheme = base.colorScheme.copyWith(
      brightness: Brightness.dark,
      primary: colors.accent,
      onPrimary: colors.onAccent,
      surface: _TourPalette.background,
      onSurface: Colors.white,
    );
    return Dialog.fullscreen(
      backgroundColor: _TourPalette.background,
      child: Theme(
        data: base.copyWith(
          brightness: Brightness.dark,
          colorScheme: scheme,
          scaffoldBackgroundColor: _TourPalette.background,
          textTheme: base.textTheme.apply(
            bodyColor: Colors.white,
            displayColor: Colors.white,
          ),
          iconTheme: base.iconTheme.copyWith(color: _TourPalette.muted),
        ),
        child: const HelpTourDialog(),
      ),
    );
  },
);

/// Full-screen tour through the app's zones: one real screenshot per module,
/// presented as a phone-sized slide with the same icon and label used by the
/// navigation bar.
class HelpTourDialog extends StatefulWidget {
  const HelpTourDialog({super.key});

  @override
  State<HelpTourDialog> createState() => _HelpTourDialogState();
}

class _HelpTourDialogState extends State<HelpTourDialog> {
  final _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _goTo(int page, int total) {
    _controller.animateToPage(
      page.clamp(0, total - 1),
      duration: const Duration(milliseconds: 340),
      curve: Curves.easeOutCubic,
    );
  }

  void _next(int total) {
    if (_page >= total - 1) {
      Navigator.of(context).pop();
      return;
    }
    _goTo(_page + 1, total);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final steps = _tourSteps(l10n);
    final total = steps.length;
    final size = MediaQuery.sizeOf(context);
    final horizontal =
        size.width >= 900 || (size.width > size.height && size.height < 600);

    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            _TourPalette.background,
            _TourPalette.backgroundRaised,
            _TourPalette.background,
          ],
          stops: [0, 0.55, 1],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -180,
            right: -120,
            child: _AmbientGlow(color: colors.accent, size: 460),
          ),
          Positioned(
            bottom: -220,
            left: -140,
            child: _AmbientGlow(color: colors.blue, size: 420, opacity: 0.11),
          ),
          SafeArea(
            child: Column(
              children: [
                _TourTopBar(
                  step: _page + 1,
                  total: total,
                  wide: horizontal,
                  onClose: () => Navigator.of(context).pop(),
                ),
                _TourProgress(page: _page, total: total, wide: horizontal),
                Expanded(
                  child: PageView.builder(
                    key: const Key('help-tour-pages'),
                    controller: _controller,
                    physics: const PageScrollPhysics(),
                    itemCount: total,
                    onPageChanged: (page) => setState(() => _page = page),
                    itemBuilder: (context, index) =>
                        _TourSlide(step: steps[index], wide: horizontal),
                  ),
                ),
                _TourFooter(
                  page: _page,
                  total: total,
                  wide: horizontal,
                  onPrev: _page == 0 ? null : () => _goTo(_page - 1, total),
                  onNext: () => _next(total),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TourTopBar extends StatelessWidget {
  final int step;
  final int total;
  final bool wide;
  final VoidCallback onClose;

  const _TourTopBar({
    required this.step,
    required this.total,
    required this.wide,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(wide ? 36 : 20, wide ? 18 : 12, 10, 8),
      child: Row(
        children: [
          Container(
            width: wide ? 44 : 40,
            height: wide ? 44 : 40,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  colors.accent,
                  Color.lerp(colors.accent, Colors.white, 0.22)!,
                ],
              ),
              borderRadius: BorderRadius.circular(BrainRadius.scale(13)),
              boxShadow: BrainShadows.glow(colors.accent),
            ),
            child: Icon(
              Icons.school_outlined,
              size: wide ? 23 : 21,
              color: colors.onAccent,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.helpTitle,
                  style: TextStyle(
                    fontSize: wide ? 18 : 16,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.helpTourStepOf(step, total),
                  key: const Key('help-tour-progress'),
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: _TourPalette.faint,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            key: const Key('help-tour-skip'),
            tooltip: l10n.helpTourSkip,
            onPressed: onClose,
            style: IconButton.styleFrom(
              foregroundColor: _TourPalette.muted,
              backgroundColor: Colors.white.withValues(alpha: 0.06),
            ),
            icon: const Icon(Icons.close_rounded, size: 20),
          ),
        ],
      ),
    );
  }
}

class _TourProgress extends StatelessWidget {
  final int page;
  final int total;
  final bool wide;

  const _TourProgress({
    required this.page,
    required this.total,
    required this.wide,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final fraction = (page + 1) / total;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: wide ? 36 : 20),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(2),
        child: SizedBox(
          height: 3,
          child: LayoutBuilder(
            builder: (context, constraints) => Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: Colors.white.withValues(alpha: 0.08)),
                Align(
                  alignment: Alignment.centerLeft,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 320),
                    curve: Curves.easeOutCubic,
                    width: constraints.maxWidth * fraction,
                    color: colors.accent,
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

class _TourSlide extends StatelessWidget {
  final _TourStep step;
  final bool wide;

  const _TourSlide({required this.step, required this.wide});

  @override
  Widget build(BuildContext context) {
    if (wide) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 8),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1160),
            child: Row(
              children: [
                Expanded(
                  flex: 5,
                  child: Center(child: _PhoneStage(step: step)),
                ),
                const SizedBox(width: 48),
                Expanded(flex: 4, child: _SlideCopy(step: step, wide: true)),
              ],
            ),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 2),
      child: Column(
        children: [
          Expanded(
            child: Center(child: _PhoneStage(step: step)),
          ),
          const SizedBox(height: 12),
          _SlideCopy(step: step, wide: false),
        ],
      ),
    );
  }
}

class _SlideCopy extends StatelessWidget {
  final _TourStep step;
  final bool wide;

  const _SlideCopy({required this.step, required this.wide});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final align = wide ? CrossAxisAlignment.start : CrossAxisAlignment.center;
    final textAlign = wide ? TextAlign.start : TextAlign.center;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: align,
      children: [
        Text(
          step.chapter,
          textAlign: textAlign,
          style: TextStyle(
            fontSize: wide ? 10.5 : 9.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.4,
            height: 1.2,
            color: colors.accentText,
          ),
        ),
        SizedBox(height: wide ? 12 : 7),
        Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: EdgeInsets.all(wide ? 9 : 6),
              decoration: BoxDecoration(
                color: colors.accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(BrainRadius.scale(10)),
              ),
              child: Icon(
                step.icon,
                size: wide ? 22 : 16,
                color: colors.accent,
              ),
            ),
            SizedBox(width: wide ? 12 : 8),
            Flexible(
              child: Text(
                step.title,
                textAlign: textAlign,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: wide ? 30 : 19,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                  height: 1.15,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: wide ? 16 : 7),
        Text(
          step.description,
          textAlign: textAlign,
          maxLines: wide ? 6 : 3,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: wide ? 15.5 : 12.5,
            height: 1.5,
            color: _TourPalette.muted,
          ),
        ),
      ],
    );
  }
}

class _TourFooter extends StatelessWidget {
  final int page;
  final int total;
  final bool wide;
  final VoidCallback? onPrev;
  final VoidCallback onNext;

  const _TourFooter({
    required this.page,
    required this.total,
    required this.wide,
    required this.onPrev,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final isLast = page >= total - 1;
    return Padding(
      padding: EdgeInsets.fromLTRB(wide ? 36 : 16, 6, wide ? 36 : 16, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 8,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                key: const Key('help-tour-dots'),
                children: [
                  for (var i = 0; i < total; i++)
                    AnimatedContainer(
                      key: i == page ? const Key('help-tour-dot-active') : null,
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: i == page ? 18 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: i == page
                            ? colors.accent
                            : Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              TextButton.icon(
                key: const Key('help-tour-prev'),
                onPressed: onPrev,
                style: TextButton.styleFrom(
                  foregroundColor: _TourPalette.muted,
                  disabledForegroundColor: _TourPalette.faint.withValues(
                    alpha: 0.5,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                icon: const Icon(Icons.arrow_back_rounded, size: 18),
                label: Text(l10n.goBack),
              ),
              const Spacer(),
              FilledButton.icon(
                key: const Key('help-tour-next'),
                onPressed: onNext,
                style: FilledButton.styleFrom(
                  backgroundColor: colors.accent,
                  foregroundColor: colors.onAccent,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  minimumSize: const Size(0, 44),
                ),
                icon: Icon(
                  isLast ? Icons.check_rounded : Icons.arrow_forward_rounded,
                  size: 18,
                ),
                label: Text(isLast ? l10n.helpTourFinish : l10n.helpTourNext),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PhoneStage extends StatelessWidget {
  final _TourStep step;

  const _PhoneStage({required this.step});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        const aspect = 390 / 844;
        var height = constraints.maxHeight;
        var width = height * aspect;
        if (width > constraints.maxWidth) {
          width = constraints.maxWidth;
          height = width / aspect;
        }
        final radius = (width * 0.085).clamp(20.0, 38.0);
        final bezel = (width * 0.018).clamp(4.0, 7.0);
        return SizedBox(
          width: width,
          height: height,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xFF07060A),
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.14),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: colors.accent.withValues(alpha: 0.16),
                  blurRadius: 54,
                  spreadRadius: -10,
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.6),
                  blurRadius: 34,
                  offset: const Offset(0, 20),
                ),
              ],
            ),
            child: Padding(
              padding: EdgeInsets.all(bezel),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(radius - bezel),
                child: ColoredBox(
                  color: const Color(0xFF0D0B12),
                  child: step.scrollable
                      ? _ScrollablePhoneShot(step: step)
                      : _PhoneShot(step: step),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PhoneShot extends StatelessWidget {
  final _TourStep step;

  const _PhoneShot({required this.step});

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      step.asset,
      fit: BoxFit.contain,
      width: double.infinity,
      height: double.infinity,
      cacheWidth: 900,
      gaplessPlayback: true,
      semanticLabel: step.title,
      errorBuilder: (_, __, ___) => _ShotError(icon: step.icon),
    );
  }
}

class _ScrollablePhoneShot extends StatefulWidget {
  final _TourStep step;

  const _ScrollablePhoneShot({required this.step});

  @override
  State<_ScrollablePhoneShot> createState() => _ScrollablePhoneShotState();
}

class _ScrollablePhoneShotState extends State<_ScrollablePhoneShot> {
  final _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    return Stack(
      children: [
        Positioned.fill(
          child: Scrollbar(
            controller: _controller,
            thumbVisibility: true,
            thickness: 3,
            radius: const Radius.circular(2),
            child: SingleChildScrollView(
              key: const Key('help-tour-scroll'),
              controller: _controller,
              physics: const BouncingScrollPhysics(),
              child: AspectRatio(
                // The only scrollable slide is Settings, generated by the
                // visual harness at this exact ratio.
                aspectRatio: 780 / 3900,
                child: Image.asset(
                  widget.step.asset,
                  fit: BoxFit.fitWidth,
                  width: double.infinity,
                  cacheWidth: 900,
                  gaplessPlayback: true,
                  semanticLabel: widget.step.title,
                  errorBuilder: (_, __, ___) =>
                      _ShotError(icon: widget.step.icon),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 10,
          right: 10,
          bottom: 10,
          child: IgnorePointer(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: const Color(0xFF14111C),
                borderRadius: BorderRadius.circular(99),
                border: Border.all(
                  color: colors.accent.withValues(alpha: 0.45),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.35),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.swipe_vertical_rounded,
                    size: 14,
                    color: colors.accent,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      l10n.helpSlideScrollHint,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10,
                        height: 1.25,
                        fontWeight: FontWeight.w500,
                        color: _TourPalette.muted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ShotError extends StatelessWidget {
  final IconData icon;

  const _ShotError({required this.icon});

  @override
  Widget build(BuildContext context) {
    return Center(child: Icon(icon, size: 48, color: _TourPalette.faint));
  }
}

class _AmbientGlow extends StatelessWidget {
  final Color color;
  final double size;
  final double opacity;

  const _AmbientGlow({
    required this.color,
    required this.size,
    this.opacity = 0.2,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              color.withValues(alpha: opacity),
              color.withValues(alpha: 0),
            ],
          ),
        ),
      ),
    );
  }
}

abstract final class _TourPalette {
  static const background = Color(0xFF08070D);
  static const backgroundRaised = Color(0xFF120E1C);
  static const muted = Color(0xFFA8A2B8);
  static const faint = Color(0xFF77718A);
}

/// One zone of the app. Icons and labels come from [AppNavTabs] so the tour
/// matches the real navigation bar.
typedef _TourStep = ({
  String chapter,
  String asset,
  IconData icon,
  String title,
  String description,
  bool scrollable,
});

List<_TourStep> _tourSteps(AppLocalizations l10n) {
  String label(String tabId) => AppNavTabs.byId(tabId).label(l10n);
  IconData icon(String tabId) => AppNavTabs.byId(tabId).icon;

  return [
    (
      chapter: l10n.helpChapterStart,
      asset: 'assets/help/dashboard.png',
      icon: icon('dashboard'),
      title: label('dashboard'),
      description: l10n.helpDashboardDesc,
      scrollable: false,
    ),
    (
      chapter: l10n.helpChapterStart,
      asset: 'assets/help/tasks.png',
      icon: icon('tasks'),
      title: label('tasks'),
      description: l10n.helpTasksDesc,
      scrollable: false,
    ),
    (
      chapter: l10n.helpChapterOrganize,
      asset: 'assets/help/projects.png',
      icon: icon('projects'),
      title: label('projects'),
      description: l10n.helpProjectsDesc,
      scrollable: false,
    ),
    (
      chapter: l10n.helpChapterOrganize,
      asset: 'assets/help/goals.png',
      icon: icon('goals'),
      title: label('goals'),
      description: l10n.helpGoalsDesc,
      scrollable: false,
    ),
    (
      chapter: l10n.helpChapterOrganize,
      asset: 'assets/help/notes.png',
      icon: icon('notes'),
      title: label('notes'),
      description: l10n.helpNotesDesc,
      scrollable: false,
    ),
    (
      chapter: l10n.helpChapterOrganize,
      asset: 'assets/help/diary.png',
      icon: icon('diary'),
      title: label('diary'),
      description: l10n.helpDiaryDesc,
      scrollable: false,
    ),
    (
      chapter: l10n.helpChapterPlan,
      asset: 'assets/help/calendar.png',
      icon: icon('calendar'),
      title: label('calendar'),
      description: l10n.helpCalendarDesc,
      scrollable: false,
    ),
    (
      chapter: l10n.helpChapterMoney,
      asset: 'assets/help/finance.png',
      icon: icon('finance'),
      title: label('finance'),
      description: l10n.helpFinanceDesc,
      scrollable: false,
    ),
    (
      chapter: l10n.helpChapterCollections,
      asset: 'assets/help/trips.png',
      icon: icon('trips'),
      title: label('trips'),
      description: l10n.helpTripsDesc,
      scrollable: false,
    ),
    (
      chapter: l10n.helpChapterCollections,
      asset: 'assets/help/parking.png',
      icon: icon('parking'),
      title: label('parking'),
      description: l10n.helpParkingDesc,
      scrollable: false,
    ),
    (
      chapter: l10n.helpChapterCollections,
      asset: 'assets/help/media.png',
      icon: icon('media'),
      title: label('media'),
      description: l10n.helpMediaDesc,
      scrollable: false,
    ),
    (
      chapter: l10n.helpChapterCollections,
      asset: 'assets/help/games.png',
      icon: icon('games'),
      title: label('games'),
      description: l10n.helpGamesDesc,
      scrollable: false,
    ),
    (
      chapter: l10n.helpChapterCollections,
      asset: 'assets/help/books.png',
      icon: icon('books'),
      title: label('books'),
      description: l10n.helpBooksDesc,
      scrollable: false,
    ),
    (
      chapter: l10n.helpChapterHealth,
      asset: 'assets/help/medications.png',
      icon: icon('medications'),
      title: label('medications'),
      description: l10n.helpMedicationsDesc,
      scrollable: false,
    ),
    (
      chapter: l10n.helpChapterHealth,
      asset: 'assets/help/gym.png',
      icon: icon('gym'),
      title: label('gym'),
      description: l10n.helpGymDesc,
      scrollable: false,
    ),
    (
      chapter: l10n.helpChapterSettings,
      asset: 'assets/help/settings.png',
      icon: Icons.settings_outlined,
      title: l10n.settings,
      description: l10n.helpSettingsDesc,
      scrollable: true,
    ),
  ];
}
