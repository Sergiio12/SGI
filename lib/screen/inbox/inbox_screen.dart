// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../config/design/app_colors.dart';
import '../../config/design/tokens.dart';
import '../../l10n/app_localizations.dart';
import '../../models/official_notification.dart';
import '../../providers/settings_provider.dart';
import '../../services/official_notification_service.dart';
import '../../utils/external_launcher.dart';
import '../../utils/notification_service_v2.dart';
import '../../widgets/search_field.dart';

/// Official announcements published by the developer.
///
/// The feed is a public JSON file fetched from GitHub; the last valid copy is
/// cached so the screen works offline. This is deliberately not the bundled
/// version history: release notes stay in [ChangelogDialog], which is shown
/// after an update.
class InboxScreen extends StatefulWidget {
  /// The screen refreshes the feed when opened. Tests that only render a
  /// cached feed pass false to stay off the network.
  final bool autoRefresh;

  /// Optional trust overrides used by widget tests; production uses the
  /// compiled-in official feed policy.
  final Map<String, String>? trustedKeys;
  final bool? allowUnsignedMigration;

  const InboxScreen({
    super.key,
    this.autoRefresh = true,
    this.trustedKeys,
    this.allowUnsignedMigration,
  });

  @override
  State<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends State<InboxScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  bool _unreadOnly = false;
  bool _refreshing = false;
  bool _offline = false;
  List<OfficialNotification> _items = const [];
  Set<String> _seen = const {};
  DateTime? _fetchedAt;

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsProvider>();
    _seen = settings.officialNotificationSeenIds;
    _refreshing = widget.autoRefresh;
    unawaited(_loadCached());
    if (widget.autoRefresh) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_refresh(force: false));
      });
    }
  }

  Future<void> _loadCached() async {
    final settings = context.read<SettingsProvider>();
    final feed = await OfficialNotificationService.loadCached(
      settings,
      trustedKeys: widget.trustedKeys,
      allowUnsignedMigration: widget.allowUnsignedMigration,
    );
    if (!mounted) return;
    setState(() {
      _items = feed.items;
      _fetchedAt = feed.fetchedAt;
      _seen = settings.officialNotificationSeenIds;
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  int get _unread => _items.where((item) => !item.isRead(_seen)).length;

  List<OfficialNotification> get _filtered {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return _items;
    return _items
        .where(
          (item) =>
              item.title.toLowerCase().contains(query) ||
              item.body.toLowerCase().contains(query),
        )
        .toList();
  }

  Future<void> _refresh({required bool force}) async {
    final settings = context.read<SettingsProvider>();
    if (mounted) setState(() => _refreshing = true);
    final feed = await OfficialNotificationService.refresh(
      settings,
      force: force,
      trustedKeys: widget.trustedKeys,
      allowUnsignedMigration: widget.allowUnsignedMigration,
    );
    if (!mounted) return;
    setState(() {
      _items = feed.items;
      _fetchedAt = feed.fetchedAt;
      _offline = feed.failed;
      _seen = settings.officialNotificationSeenIds;
      _refreshing = false;
    });
  }

  Future<void> _markSeen(Iterable<String> ids) async {
    final settings = context.read<SettingsProvider>();
    await settings.markOfficialNotificationsSeen(ids);
    if (!mounted) return;
    setState(() => _seen = settings.officialNotificationSeenIds);
  }

  Future<void> _markAllRead() async {
    if (_unread == 0) return;
    final l10n = AppLocalizations.of(context);
    await _markSeen(_items.map((item) => item.id));
    if (!mounted) return;
    showSuccessNotification(l10n.officialNotificationsMarkedRead);
  }

  Future<void> _open(OfficialNotification notification) async {
    await _markSeen([notification.id]);
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: BrainColors.of(context).card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => _NotificationSheet(
        notification: notification,
        onOpenLink: notification.url == null
            ? null
            : () => _openLink(sheetContext, notification),
      ),
    );
  }

  Future<void> _openLink(
    BuildContext sheetContext,
    OfficialNotification notification,
  ) async {
    final url = notification.url;
    if (url == null) return;
    final launched = await launchExternalUri(url);
    if (!mounted || !sheetContext.mounted) return;
    if (!launched) {
      showErrorDialog(AppLocalizations.of(context).errorOccurred);
      return;
    }
    Navigator.of(sheetContext).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final filtered = _filtered;
    final visible = _unreadOnly
        ? filtered.where((item) => !item.isRead(_seen)).toList()
        : filtered;
    final searching = _query.trim().isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.officialNotificationsTitle),
        actions: [
          IconButton(
            tooltip: l10n.officialNotificationsRefresh,
            onPressed: _refreshing ? null : () => _refresh(force: true),
            icon: _refreshing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: () => _refresh(force: true),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              _FeedHero(
                unread: _unread,
                total: _items.length,
                latestAt: _items.isEmpty ? null : _items.first.publishedAt,
                fetchedAt: _fetchedAt,
                offline: _offline,
                onMarkAllRead: _unread == 0 ? null : _markAllRead,
              ),
              const SizedBox(height: 16),
              AppSearchField(
                controller: _searchController,
                hintText: l10n.searchNotificationsHint,
                onChanged: (value) => setState(() => _query = value),
                onCleared: () => setState(() => _query = ''),
              ),
              const SizedBox(height: 22),
              _FeedHeader(
                count: _items.length,
                unread: _unread,
                unreadOnly: _unreadOnly,
                onFilterChanged: (value) => setState(() => _unreadOnly = value),
              ),
              const SizedBox(height: 12),
              if (_items.isEmpty && _refreshing)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_items.isEmpty)
                _emptyState(context, searching: searching)
              else if (visible.isEmpty)
                _noVisibleState(context)
              else
                for (final notification in visible)
                  _NotificationCard(
                    notification: notification,
                    unread: !notification.isRead(_seen),
                    onTap: () => _open(notification),
                  ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _emptyState(BuildContext context, {required bool searching}) {
    final l10n = AppLocalizations.of(context);
    if (searching) return _noResultsState(context);
    if (_offline) {
      return AppSearchEmptyState(
        icon: Icons.cloud_off_rounded,
        title: l10n.officialNotificationsEmptyTitle,
        message: l10n.officialNotificationsOffline,
        actionLabel: l10n.retry,
        onAction: () => _refresh(force: true),
      );
    }
    return AppSearchEmptyState(
      icon: Icons.campaign_outlined,
      title: l10n.officialNotificationsEmptyTitle,
      message: l10n.officialNotificationsEmptyMessage,
    );
  }

  Widget _noVisibleState(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (_unreadOnly) {
      return AppSearchEmptyState(
        icon: Icons.mark_email_read_outlined,
        title: l10n.officialNotificationsNoUnreadTitle,
        message: l10n.officialNotificationsNoUnreadMessage,
        actionLabel: l10n.clearFilters,
        onAction: () => setState(() => _unreadOnly = false),
      );
    }
    return _noResultsState(context);
  }

  Widget _noResultsState(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppSearchEmptyState(
      icon: Icons.search_off_rounded,
      title: l10n.noResults,
      message: l10n.financeNoResultsMsg,
      actionLabel: l10n.clearFilters,
      onAction: () {
        _searchController.clear();
        setState(() => _query = '');
      },
    );
  }
}

class _FeedHero extends StatelessWidget {
  final int unread;
  final int total;
  final DateTime? latestAt;
  final DateTime? fetchedAt;
  final bool offline;
  final VoidCallback? onMarkAllRead;

  const _FeedHero({
    required this.unread,
    required this.total,
    required this.latestAt,
    required this.fetchedAt,
    required this.offline,
    required this.onMarkAllRead,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final dateFormat = DateFormat.yMMMd(locale);
    final date = latestAt ?? fetchedAt;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            colors.accent.withValues(alpha: 0.2),
            colors.blue.withValues(alpha: 0.06),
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
              Icons.auto_awesome_rounded,
              size: 130,
              color: colors.accent.withValues(alpha: 0.055),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: colors.accent.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(
                          BrainRadius.scale(12),
                        ),
                        border: Border.all(
                          color: colors.accent.withValues(alpha: 0.26),
                        ),
                      ),
                      child: Icon(
                        Icons.campaign_outlined,
                        size: 21,
                        color: colors.accentText,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        l10n.officialNotificationsLatest.toUpperCase(),
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                          color: colors.accentText,
                        ),
                      ),
                    ),
                    if (unread > 0)
                      _UnreadBadge(
                        label: l10n.officialNotificationUnread(unread),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  total == 0
                      ? l10n.officialNotificationsEmptyTitle
                      : l10n.officialNotificationsDeveloperTitle,
                  maxLines: 2,
                  style: TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                    letterSpacing: -0.6,
                    color: colors.textPrimary,
                  ),
                ),
                if (total > 0 && date != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    dateFormat.format(date),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: colors.textSecondary,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Text(
                  total == 0
                      ? l10n.officialNotificationsEmptyMessage
                      : unread > 0
                      ? l10n.officialNotificationsUnreadHint(unread)
                      : l10n.officialNotificationsUpToDate,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.45,
                    color: colors.textSecondary,
                  ),
                ),
                if (fetchedAt != null) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(
                        offline ? Icons.cloud_off_rounded : Icons.sync_rounded,
                        size: 13,
                        color: colors.textTertiary,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          offline
                              ? l10n.officialNotificationsOffline
                              : l10n.officialNotificationsUpdatedAt(
                                  DateFormat.yMMMd(
                                    locale,
                                  ).add_Hm().format(fetchedAt!),
                                ),
                          style: TextStyle(
                            fontSize: 11,
                            height: 1.35,
                            color: colors.textTertiary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                if (onMarkAllRead != null) ...[
                  const SizedBox(height: 10),
                  TextButton.icon(
                    onPressed: onMarkAllRead,
                    style: TextButton.styleFrom(
                      foregroundColor: colors.accentText,
                      padding: const EdgeInsets.only(right: 12),
                    ),
                    icon: const Icon(Icons.done_all_rounded, size: 18),
                    label: Text(l10n.markAllAsRead),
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

class _FeedHeader extends StatelessWidget {
  final int count;
  final int unread;
  final bool unreadOnly;
  final ValueChanged<bool> onFilterChanged;

  const _FeedHeader({
    required this.count,
    required this.unread,
    required this.unreadOnly,
    required this.onFilterChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: colors.accent.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.inbox_rounded,
                size: 18,
                color: colors.accentText,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.officialNotificationsFeedTitle,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.1,
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l10n.officialNotificationsFeedSubtitle,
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
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _FilterChip(
              label: l10n.officialNotificationsFilterAll,
              count: count,
              selected: !unreadOnly,
              onTap: () => onFilterChanged(false),
            ),
            _FilterChip(
              label: l10n.officialNotificationsFilterUnread,
              count: unread,
              selected: unreadOnly,
              onTap: () => onFilterChanged(true),
            ),
          ],
        ),
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final radius = BorderRadius.circular(20);
    return Material(
      color: selected
          ? colors.accent.withValues(alpha: 0.14)
          : colors.surface.withValues(alpha: 0.5),
      borderRadius: radius,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 6, 7, 6),
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(
              color: selected
                  ? colors.accent.withValues(alpha: 0.45)
                  : colors.hairline,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? colors.accentText : colors.textSecondary,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: selected
                      ? colors.accent.withValues(alpha: 0.2)
                      : colors.surfaceVariant,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: selected ? colors.accentText : colors.textTertiary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  final OfficialNotification notification;
  final bool unread;
  final VoidCallback onTap;

  const _NotificationCard({
    required this.notification,
    required this.unread,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final style = _typeStyle(colors);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: colors.card,
        borderRadius: BorderRadius.circular(BrainRadius.scale(18)),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(BrainRadius.scale(18)),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(BrainRadius.scale(18)),
              border: Border.all(
                color: unread
                    ? colors.accent.withValues(alpha: 0.3)
                    : colors.hairline,
              ),
            ),
            padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: style.color.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(style.icon, size: 18, color: style.color),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              if (unread) ...[
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    color: colors.accent,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 7),
                              ],
                              Expanded(
                                child: Text(
                                  notification.title,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.2,
                                    color: colors.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            [
                              if (notification.publishedAt != null)
                                DateFormat.yMMMd(
                                  locale,
                                ).format(notification.publishedAt!),
                              _typeLabel(l10n),
                            ].join(' · '),
                            style: TextStyle(
                              fontSize: 10.5,
                              color: colors.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 19,
                      color: colors.textTertiary,
                    ),
                  ],
                ),
                const SizedBox(height: 9),
                Text(
                  notification.body,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  ({IconData icon, Color color}) _typeStyle(BrainColors colors) {
    return switch (notification.type) {
      OfficialNotificationType.update => (
        icon: Icons.system_update_rounded,
        color: colors.blue,
      ),
      OfficialNotificationType.warning => (
        icon: Icons.warning_amber_rounded,
        color: colors.orange,
      ),
      OfficialNotificationType.info => (
        icon: Icons.campaign_outlined,
        color: colors.accent,
      ),
    };
  }

  String _typeLabel(AppLocalizations l10n) {
    return switch (notification.type) {
      OfficialNotificationType.update => l10n.officialNotificationsTypeUpdate,
      OfficialNotificationType.warning => l10n.notificationTypeWarning,
      OfficialNotificationType.info => l10n.notificationTypeInfo,
    };
  }
}

class _NotificationSheet extends StatelessWidget {
  final OfficialNotification notification;
  final VoidCallback? onOpenLink;

  const _NotificationSheet({required this.notification, this.onOpenLink});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final isUpdate = notification.type == OfficialNotificationType.update;
    final date = notification.publishedAt;
    final typeLabel = isUpdate
        ? l10n.officialNotificationsTypeUpdate
        : notification.type == OfficialNotificationType.warning
        ? l10n.notificationTypeWarning
        : l10n.notificationTypeInfo;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              notification.title,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                height: 1.2,
                letterSpacing: -0.4,
                color: colors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              [
                if (date != null)
                  DateFormat.yMMMd(locale).add_Hm().format(date.toLocal()),
                typeLabel,
              ].join(' · '),
              style: TextStyle(fontSize: 11.5, color: colors.textTertiary),
            ),
            const SizedBox(height: 16),
            Text(
              notification.body,
              style: TextStyle(
                fontSize: 14,
                height: 1.5,
                color: colors.textPrimary,
              ),
            ),
            if (onOpenLink != null) ...[
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: onOpenLink,
                  icon: Icon(
                    isUpdate
                        ? Icons.system_update_rounded
                        : Icons.open_in_new_rounded,
                    size: 18,
                  ),
                  label: Text(
                    isUpdate
                        ? l10n.officialNotificationsUpdateAction
                        : l10n.officialNotificationsOpenLink,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l10n.close),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UnreadBadge extends StatelessWidget {
  final String label;

  const _UnreadBadge({required this.label});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: colors.accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: colors.accentText,
        ),
      ),
    );
  }
}
