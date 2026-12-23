// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/material.dart';

import '../../config/design/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../../utils/device_timezone.dart';
import 'settings_page.dart';
import 'settings_tile.dart';

/// Settings row that shows the active IANA zone and opens the shared picker.
class TimezonePickerTile extends StatelessWidget {
  final String timezone;
  final ValueChanged<String> onChanged;

  /// Called for the "Use device time zone" row so the caller can also mark the
  /// zone as automatic (follow future device/OS changes). Falls back to
  /// [onChanged] when omitted.
  final ValueChanged<String>? onUseDevice;
  final EdgeInsetsGeometry margin;

  const TimezonePickerTile({
    super.key,
    required this.timezone,
    required this.onChanged,
    this.onUseDevice,
    this.margin = const EdgeInsets.symmetric(vertical: 1),
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final city = timezoneCity(timezone);
    final offset = timezoneOffsetLabel(timezone);
    return SettingsTile(
      icon: Icons.public_rounded,
      title: l10n.dailySummaryTimezone,
      // UTC has no city, so "UTC · UTC" read as a bug.
      subtitle: city == offset ? city : '$city · $offset',
      margin: margin,
      onTap: () => showTimezonePicker(
        context: context,
        current: timezone,
        onChanged: onChanged,
        onUseDevice: onUseDevice,
      ),
    );
  }
}

/// Opens a searchable list of every IANA zone plus an "automatic" device row.
Future<void> showTimezonePicker({
  required BuildContext context,
  required String current,
  required ValueChanged<String> onChanged,
  ValueChanged<String>? onUseDevice,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: BrainColors.of(context).card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: FractionallySizedBox(
        heightFactor: 0.85,
        child: _TimezonePickerSheet(
          current: current,
          onChanged: onChanged,
          onUseDevice: onUseDevice,
        ),
      ),
    ),
  );
}

class _TimezonePickerSheet extends StatefulWidget {
  final String current;
  final ValueChanged<String> onChanged;
  final ValueChanged<String>? onUseDevice;

  const _TimezonePickerSheet({
    required this.current,
    required this.onChanged,
    required this.onUseDevice,
  });

  @override
  State<_TimezonePickerSheet> createState() => _TimezonePickerSheetState();
}

class _TimezonePickerSheetState extends State<_TimezonePickerSheet> {
  final _searchController = TextEditingController();
  String _query = '';
  String? _deviceTimezone;
  List<TimezoneChoice>? _choices;

  @override
  void initState() {
    super.initState();
    _choices = timezoneChoices();
    unawaited(_loadDeviceTimezone());
  }

  Future<void> _loadDeviceTimezone() async {
    final value = await detectDeviceTimezone();
    if (mounted) setState(() => _deviceTimezone = value);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<TimezoneChoice> get _filtered {
    final all = _choices ?? const <TimezoneChoice>[];
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return all;
    // Every offset label starts with "UTC", so matching it for a plain text
    // query would turn "UTC" into the whole catalog. Only search offsets when
    // the query contains a number ("+02", "-05").
    final searchOffset = q.contains(RegExp(r'\d'));
    return all
        .where(
          (choice) =>
              choice.city.toLowerCase().contains(q) ||
              choice.region.toLowerCase().contains(q) ||
              choice.id.toLowerCase().contains(q) ||
              (searchOffset && choice.offsetLabel.toLowerCase().contains(q)),
        )
        .toList();
  }

  bool _matchesDevice(String device) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    final searchOffset = q.contains(RegExp(r'\d'));
    return device.toLowerCase().contains(q) ||
        timezoneCity(device).toLowerCase().contains(q) ||
        (searchOffset && timezoneOffsetLabel(device).toLowerCase().contains(q));
  }

  void _select(String timezone) {
    widget.onChanged(timezone);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final device = _deviceTimezone;
    final showDevice = device != null && _matchesDevice(device);

    return SettingsSheet(
      title: l10n.selectTimezone,
      expand: true,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: TextField(
              selectAllOnFocus: false,
              controller: _searchController,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: l10n.timezoneSearchHint,
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: l10n.clearSearch,
                        icon: const Icon(Icons.clear_rounded, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                      ),
                isDense: true,
              ),
              onChanged: (value) => setState(() => _query = value),
            ),
          ),
          const SizedBox(height: 8),
          Divider(height: 1, color: colors.hairline),
          Expanded(
            child: Builder(
              builder: (context) {
                final choices = _filtered;
                if (!showDevice && choices.isEmpty) {
                  return Center(
                    child: Text(
                      l10n.timezoneNoResults,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: colors.textSecondary),
                    ),
                  );
                }
                return ListView.builder(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  itemCount: choices.length + (showDevice ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (showDevice && index == 0) {
                      final deviceId = device;
                      final selected = widget.current == deviceId;
                      return ListTile(
                        leading: Icon(
                          Icons.phone_android_rounded,
                          color: colors.textSecondary,
                        ),
                        title: Text(l10n.timezoneUseDevice),
                        subtitle: Text(
                          '${timezoneCity(deviceId)} · ${timezoneOffsetLabel(deviceId)}'
                          '${selected ? ' · ${l10n.timezoneAutomatic}' : ''}',
                        ),
                        trailing: selected
                            ? Icon(
                                Icons.check_rounded,
                                color: colors.accentText,
                              )
                            : null,
                        onTap: () {
                          final onUseDevice = widget.onUseDevice;
                          if (onUseDevice != null) {
                            onUseDevice(deviceId);
                          } else {
                            widget.onChanged(deviceId);
                          }
                          Navigator.pop(context);
                        },
                      );
                    }
                    final choice = choices[index - (showDevice ? 1 : 0)];
                    final selected = choice.id == widget.current;
                    return ListTile(
                      title: Text(
                        choice.city,
                        style: TextStyle(
                          color: selected ? colors.accentText : null,
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                      subtitle: Text(
                        '${choice.region} · ${choice.offsetLabel}',
                      ),
                      trailing: selected
                          ? Icon(
                              Icons.check_rounded,
                              color: colors.accentText,
                            )
                          : null,
                      onTap: () => _select(choice.id),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
