// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/design/app_colors.dart';
import '../core/floating_ui_state.dart';
import 'global_settings.dart';
import 'localization.dart';

// ─── Enums & Data Model ──────────────────────────────────────────────────────

/// The three user-facing message kinds.
///
/// [success] is always temporary. [info] and [warning] are the only kinds a
/// fixed banner may show: they stay until the user closes them.
enum NotificationType { success, info, warning, error }

class InAppNotification {
  final String message;
  final NotificationType type;
  final Duration duration;
  final String? title;
  final VoidCallback? onAction;
  final String? actionLabel;

  const InAppNotification({
    required this.message,
    required this.type,
    this.duration = defaultDuration,
    this.title,
    this.onAction,
    this.actionLabel,
  });

  /// How long a plain notification stays on screen.
  static const Duration defaultDuration = Duration(seconds: 4);

  /// Undo-style notifications need longer: the user has to read the message
  /// *and* decide whether to act on it before the card disappears.
  static const Duration actionDuration = Duration(seconds: 6);

  /// The duration actually used for this notification.
  Duration get effectiveDuration {
    if (actionLabel == null || onAction == null) return duration;
    return duration < actionDuration ? actionDuration : duration;
  }

  String get defaultTitle {
    final l10n = currentLocalizations();
    switch (type) {
      case NotificationType.success:
        return l10n.notificationTypeSuccess;
      case NotificationType.info:
        return l10n.notificationTypeInfo;
      case NotificationType.warning:
        return l10n.notificationTypeWarning;
      case NotificationType.error:
        return l10n.errorOccurred;
    }
  }
}

/// The icon that identifies each message type.
IconData notificationTypeIcon(NotificationType type) {
  switch (type) {
    case NotificationType.success:
      return Icons.check_circle_rounded;
    case NotificationType.info:
      return Icons.info_rounded;
    case NotificationType.warning:
      return Icons.warning_amber_rounded;
    case NotificationType.error:
      return Icons.error_outline_rounded;
  }
}

/// Status colour for a message, taken from the active theme so the same card
/// reads correctly in light and dark mode.
Color notificationTypeColor(NotificationType type, BrainColors colors) {
  switch (type) {
    case NotificationType.success:
      return colors.green;
    case NotificationType.info:
      return colors.blue;
    case NotificationType.warning:
      return colors.orange;
    case NotificationType.error:
      return colors.red;
  }
}

/// The single visual language for fixed banners and success confirmations.
///
/// The card separates the title from the description. The description is
/// never truncated; on a phone the action moves under the copy so the text
/// keeps its width. An optional close button and a 4 px semantic stripe are
/// shared by fixed banners and success confirmations; the only difference is
/// their lifecycle. How several messages accumulate lives in
/// [FixedMessageStack], not here: a single card always looks the same.
class SystemMessageCard extends StatelessWidget {
  const SystemMessageCard({
    super.key,
    required this.type,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.onClose,
    this.footer,
    this.margin = EdgeInsets.zero,
  });

  final NotificationType type;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback? onClose;
  final Widget? footer;
  final EdgeInsetsGeometry margin;

  /// Informational banners stay compact; anything longer is cut at a word
  /// boundary instead of growing until it takes over the screen.
  static const int maxInfoMessageLength = 140;

  static String limitInfoMessage(String value) {
    final text = value.trim();
    final runes = text.runes.toList(growable: false);
    if (runes.length <= maxInfoMessageLength) return text;
    final limit = maxInfoMessageLength - 1;
    // Cut by code points so an emoji at the limit is never split in half.
    final prefix = String.fromCharCodes(runes.take(limit));
    var cut = prefix.lastIndexOf(' ');
    if (cut < limit ~/ 2) cut = prefix.length;
    return '${prefix.substring(0, cut).trimRight()}…';
  }

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final accent = notificationTypeColor(type, colors);
    final background = Color.alphaBlend(
      accent.withValues(alpha: 0.10),
      colors.cardElevated,
    );
    final borderColor = accent.withValues(alpha: 0.38);
    final titleText = title.trim();
    final messageText = type == NotificationType.info
        ? limitInfoMessage(message)
        : message.trim();

    final card = Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Stack(
        children: [
          // The 4 px stripe makes the category readable before the first word.
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            child: Container(width: 4, color: accent.withValues(alpha: 0.9)),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final textScale = MediaQuery.textScalerOf(context).scale(1);
                    final icon = _TypeIcon(type: type, accent: accent);
                    final action = _actionButton(colors, accent);
                    final close = onClose == null
                        ? null
                        : _closeButton(context, colors);
                    // Keep the single compact row while the copy still gets
                    // room; a long action or narrow card moves it under the
                    // copy instead of squeezing the text into a column.
                    var actionWidth = 0.0;
                    if (action != null) {
                      final painter = TextPainter(
                        text: TextSpan(
                          text: actionLabel,
                          style: DefaultTextStyle.of(context).style.merge(
                            const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        textDirection: Directionality.of(context),
                        textScaler: MediaQuery.textScalerOf(context),
                        maxLines: 1,
                      )..layout();
                      actionWidth = painter.width + 31;
                      painter.dispose();
                    }
                    final stackedLayout =
                        constraints.maxWidth < 300 ||
                        textScale >= 1.35 ||
                        actionWidth > constraints.maxWidth * 0.3;

                    final text = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (titleText.isNotEmpty)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  titleText,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    height: 1.2,
                                    letterSpacing: -0.1,
                                    color: colors.textPrimary,
                                  ),
                                ),
                              ),
                              if (stackedLayout && close != null) close,
                            ],
                          ),
                        if (messageText.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            messageText,
                            style: TextStyle(
                              fontSize: 11.5,
                              height: 1.3,
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    );

                    if (stackedLayout) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              icon,
                              const SizedBox(width: 10),
                              Expanded(child: text),
                            ],
                          ),
                          if (action != null) ...[
                            const SizedBox(height: 8),
                            Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: action,
                            ),
                          ],
                        ],
                      );
                    }

                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        icon,
                        const SizedBox(width: 8),
                        Expanded(child: text),
                        const SizedBox(width: 6),
                        if (action != null) ...[
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: constraints.maxWidth * 0.4,
                            ),
                            child: action,
                          ),
                          const SizedBox(width: 2),
                        ],
                        ?close,
                      ],
                    );
                  },
                ),
              ),
              ?footer,
            ],
          ),
        ],
      ),
    );

    return Container(width: double.infinity, margin: margin, child: card);
  }

  Widget? _actionButton(BrainColors colors, Color accent) {
    if (actionLabel == null || onAction == null) return null;
    return TextButton(
      onPressed: onAction,
      style: TextButton.styleFrom(
        foregroundColor: colors.readableText(accent),
        backgroundColor: accent.withValues(alpha: 0.18),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        minimumSize: const Size(0, 30),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              actionLabel!,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 1),
          const Icon(Icons.chevron_right_rounded, size: 14),
        ],
      ),
    );
  }

  Widget _closeButton(BuildContext context, BrainColors colors) {
    // No Tooltip here: success cards live in the root overlay, outside the
    // Navigator's Overlay, and a tooltip would assert without one. The
    // semantics label gives screen readers the same information.
    return Semantics(
      button: true,
      label: MaterialLocalizations.of(context).closeButtonTooltip,
      child: IconButton(
        onPressed: onClose,
        visualDensity: VisualDensity.compact,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
        iconSize: 16,
        color: colors.textSecondary,
        icon: const Icon(Icons.close_rounded),
      ),
    );
  }
}

class _TypeIcon extends StatelessWidget {
  const _TypeIcon({required this.type, required this.accent});

  final NotificationType type;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(notificationTypeIcon(type), size: 16, color: accent),
    );
  }
}

// ─── Temporary notifications (success only) ─────────────────────────────────

class ActiveNotification {
  final InAppNotification notification;
  final String id;
  Timer? timer;

  ActiveNotification({required this.notification})
    : id = '${DateTime.now().microsecondsSinceEpoch}_${notification.hashCode}';
}

class NotificationController extends ChangeNotifier {
  final List<ActiveNotification> _stack = [];
  static const int _maxStack = 2;

  List<ActiveNotification> get activeNotifications => List.unmodifiable(_stack);

  /// Shows a temporary standard message. Success, info, action warnings and
  /// errors share the same floating card and the configured display time;
  /// fixed screen warnings keep using [FixedMessageStack].
  void showMessage({
    required NotificationType type,
    required String message,
    String? title,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final notification = InAppNotification(
      message: message,
      title: title,
      type: type,
      duration: toastDuration,
      actionLabel: actionLabel,
      onAction: onAction,
    );
    if (type == NotificationType.success && !showSuccessMessages) return;

    // A retry loop or a double tap can produce the same message twice. Keep
    // one card instead of stacking identical confirmations on top of each
    // other.
    final duplicate = _stack.any(
      (entry) =>
          entry.notification.type == notification.type &&
          entry.notification.title == notification.title &&
          entry.notification.message == notification.message &&
          entry.notification.onAction == notification.onAction,
    );
    if (duplicate) return;

    if (_stack.length >= _maxStack) {
      _stack.last.timer?.cancel();
      _stack.removeLast();
    }

    final entry = ActiveNotification(notification: notification);
    entry.timer = Timer(
      notification.effectiveDuration,
      () => _autoDismiss(entry.id),
    );
    _stack.insert(0, entry);
    notifyListeners();
  }

  void showSuccess(
    String message, {
    String? title,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    showMessage(
      type: NotificationType.success,
      message: message,
      title: title,
      actionLabel: actionLabel,
      onAction: onAction,
    );
  }

  void dismiss(String id) {
    _stack.removeWhere((entry) {
      if (entry.id == id) {
        entry.timer?.cancel();
        return true;
      }
      return false;
    });
    notifyListeners();
  }

  void _autoDismiss(String id) {
    if (_stack.any((entry) => entry.id == id)) {
      dismiss(id);
    }
  }

  void dismissAll() {
    for (final entry in _stack) {
      entry.timer?.cancel();
    }
    _stack.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    if (identical(_globalNotificationController, this)) {
      _globalNotificationController = null;
    }
    dismissAll();
    super.dispose();
  }
}

// ─── Global helpers ─────────────────────────────────────────────────────────

NotificationController? _globalNotificationController;

void setGlobalNotificationController(NotificationController controller) {
  _globalNotificationController = controller;
}

NotificationController? getGlobalNotificationController() {
  return _globalNotificationController;
}

void _showTemporaryNotification(
  NotificationType type,
  String message, {
  String? title,
  String? actionLabel,
  VoidCallback? onAction,
}) {
  _globalNotificationController?.showMessage(
    type: type,
    message: message,
    title: title,
    actionLabel: actionLabel,
    onAction: onAction,
  );
}

void showSuccessNotification(
  String message, {
  String? title,
  String? actionLabel,
  VoidCallback? onAction,
}) {
  _showTemporaryNotification(
    NotificationType.success,
    message,
    title: title,
    actionLabel: actionLabel,
    onAction: onAction,
  );
}

// ─── Standard internal messages for one-off feedback ────────────────────────
//
// Warnings, information and errors triggered by user actions use the same
// floating [SystemMessageCard] as confirmations and disappear after the
// configured message duration. Modal message dialogs are intentionally gone;
// only user decisions (delete, discard, pick an option) still use dialogs.
// The legacy function names are kept so existing call sites stay source
// compatible.

void showErrorDialog(
  String message, {
  String? title,
  String? actionLabel,
  VoidCallback? onAction,
}) {
  _showTemporaryNotification(
    NotificationType.error,
    message,
    title: title,
    actionLabel: actionLabel,
    onAction: onAction,
  );
}

void showWarningDialog(
  String message, {
  String? title,
  String? actionLabel,
  VoidCallback? onAction,
}) {
  _showTemporaryNotification(
    NotificationType.warning,
    message,
    title: title,
    actionLabel: actionLabel,
    onAction: onAction,
  );
}

void showInfoDialog(
  String message, {
  String? title,
  String? actionLabel,
  VoidCallback? onAction,
}) {
  _showTemporaryNotification(
    NotificationType.info,
    message,
    title: title,
    actionLabel: actionLabel,
    onAction: onAction,
  );
}

// The floating standard messages are drawn in the root overlay, above every
// route. The home shell reads [successInset] and starts the module below it,
// so floating cards never cover the persistent selector or the search header.
// The inset is zero while no message is visible.
abstract final class MessageLayout {
  static final ValueNotifier<double> successInset = ValueNotifier<double>(0);

  static void updateSuccessInset(double value) {
    final next = value < 0 ? 0.0 : value;
    if ((successInset.value - next).abs() > 0.5) {
      successInset.value = next;
    }
    FloatingUiState.setSource('success', next > 0);
  }

  @visibleForTesting
  static void resetForTest() {
    successInset.value = 0;
    FloatingUiState.setSource('success', false);
  }
}

class NotificationHost extends StatefulWidget {
  final Widget child;

  const NotificationHost({required this.child, super.key});

  @override
  State<NotificationHost> createState() => _NotificationHostState();
}

class _NotificationHostState extends State<NotificationHost> {
  late final NotificationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = NotificationController();
    setGlobalNotificationController(_controller);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<NotificationController>.value(
      value: _controller,
      child: NotificationWrapper(child: widget.child),
    );
  }
}

class NotificationWrapper extends StatefulWidget {
  final Widget child;

  const NotificationWrapper({required this.child, super.key});

  @override
  State<NotificationWrapper> createState() => _NotificationWrapperState();
}

class _NotificationWrapperState extends State<NotificationWrapper> {
  final GlobalKey _cardsKey = GlobalKey();
  NotificationController? _controller;
  double _maxHeight = 0;
  bool _measureScheduled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = context.read<NotificationController>();
    if (!identical(controller, _controller)) {
      _controller?.removeListener(_handleControllerChanged);
      _controller = controller;
      controller.addListener(_handleControllerChanged);
    }
  }

  void _handleControllerChanged() {
    _scheduleMeasure();
  }

  void _scheduleMeasure() {
    if (_measureScheduled) return;
    _measureScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _measureScheduled = false;
      _publishSuccessInset();
    });
  }

  /// Success cards float at the top of the body. Their height is published so
  /// collection screens can start their sticky header below them; the cards
  /// never cover the selector or the search header.
  void _publishSuccessInset() {
    if (!mounted) return;
    final count = _controller?.activeNotifications.length ?? 0;
    final box = _cardsKey.currentContext?.findRenderObject();
    if (count == 0 || box is! RenderBox || !box.hasSize) {
      MessageLayout.updateSuccessInset(0);
      return;
    }
    final height = box.size.height > _maxHeight ? _maxHeight : box.size.height;
    MessageLayout.updateSuccessInset(height + 8);
  }

  @override
  void dispose() {
    _controller?.removeListener(_handleControllerChanged);
    MessageLayout.updateSuccessInset(0);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final safePadding = MediaQuery.paddingOf(context);
    final size = MediaQuery.sizeOf(context);
    final top = safePadding.top + kToolbarHeight + 8;
    final maxHeight = (size.height - top - safePadding.bottom - 12).clamp(
      0.0,
      size.height,
    );
    _maxHeight = maxHeight;
    _scheduleMeasure();
    return Stack(
      children: [
        widget.child,
        Positioned(
          top: top,
          left: safePadding.left + 16,
          right: safePadding.right + 16,
          child: Material(
            type: MaterialType.transparency,
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 560,
                  maxHeight: maxHeight,
                ),
                child: ClipRect(
                  child: Consumer<NotificationController>(
                    builder: (context, controller, _) {
                      _scheduleMeasure();
                      final notifications = controller.activeNotifications;
                      if (notifications.isEmpty) {
                        return const SizedBox.shrink();
                      }
                      return SingleChildScrollView(
                        physics: const ClampingScrollPhysics(),
                        child: Column(
                          key: _cardsKey,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (var i = 0; i < notifications.length; i++) ...[
                              if (i > 0) const SizedBox(height: 10),
                              _NotificationCard(
                                key: ValueKey(notifications[i].id),
                                active: notifications[i],
                                onDismiss: () =>
                                    controller.dismiss(notifications[i].id),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ─── Notification card ──────────────────────────────────────────────────────

class _NotificationCard extends StatefulWidget {
  final ActiveNotification active;
  final VoidCallback onDismiss;

  const _NotificationCard({
    required this.active,
    required this.onDismiss,
    super.key,
  });

  @override
  State<_NotificationCard> createState() => _NotificationCardState();
}

class _NotificationCardState extends State<_NotificationCard>
    with TickerProviderStateMixin {
  late final AnimationController _enterController;
  late final AnimationController _lifeController;
  late final Animation<double> _fadeAnimation;
  late final Animation<double> _slideAnimation;
  bool _dismissing = false;

  @override
  void initState() {
    super.initState();
    _enterController = AnimationController(
      duration: const Duration(milliseconds: 260),
      vsync: this,
    );
    _lifeController = AnimationController(
      duration: widget.active.notification.effectiveDuration,
      vsync: this,
    )..forward();
    final curve = CurvedAnimation(
      parent: _enterController,
      curve: Curves.easeOutCubic,
    );
    _fadeAnimation = curve;
    _slideAnimation = Tween<double>(begin: -18, end: 0).animate(curve);
    _enterController.forward();
  }

  @override
  void dispose() {
    _enterController.dispose();
    _lifeController.dispose();
    super.dispose();
  }

  void _handleDismiss() {
    if (_dismissing) return;
    _dismissing = true;

    if (MediaQuery.disableAnimationsOf(context)) {
      widget.onDismiss();
      return;
    }
    _enterController.reverse().then((_) {
      if (mounted) widget.onDismiss();
    });
  }

  /// A thin bar that empties with the same timer that dismisses the card, so
  /// the user knows how long the confirmation will stay on screen.
  Widget _lifetimeBar(BuildContext context) {
    final colors = BrainColors.of(context);
    final accent = notificationTypeColor(
      widget.active.notification.type,
      colors,
    );
    return AnimatedBuilder(
      animation: _lifeController,
      builder: (context, _) => LinearProgressIndicator(
        key: const ValueKey('notification-lifetime'),
        value: 1 - _lifeController.value,
        minHeight: 2,
        backgroundColor: accent.withValues(alpha: 0.12),
        valueColor: AlwaysStoppedAnimation<Color>(accent),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final notification = widget.active.notification;
    return AnimatedBuilder(
      animation: _enterController,
      builder: (context, child) {
        if (MediaQuery.disableAnimationsOf(context)) return child!;
        return Opacity(
          opacity: _fadeAnimation.value.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, _slideAnimation.value),
            child: child,
          ),
        );
      },
      child: Semantics(
        container: true,
        liveRegion: true,
        child: SystemMessageCard(
          type: notification.type,
          title: notification.title ?? notification.defaultTitle,
          message: notification.message,
          actionLabel: notification.actionLabel,
          onAction: notification.onAction == null
              ? null
              : () {
                  notification.onAction!.call();
                  _handleDismiss();
                },
          onClose: _handleDismiss,
          footer: _lifetimeBar(context),
        ),
      ),
    );
  }
}
