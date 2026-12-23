// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/design/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/color_spectrum_picker.dart';
import '../../widgets/settings/settings.dart';

class RegionalSettingsScreen extends StatelessWidget {
  const RegionalSettingsScreen({super.key});

  static const List<String> _currencies = [
    '\$',
    '€',
    '£',
    '¥',
    '₩',
    '₽',
    '₹',
    'R\$',
    'MX\$',
    'S/.',
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = context.watch<SettingsProvider>();

    return SettingsPage(
      title: l10n.settingsLanguageRegion,
      children: [
        SettingsSectionHeader(title: l10n.settingsLanguage),
        SettingsGroup(
          children: [
            SettingsDropdownTile(
              icon: Icons.translate_rounded,
              title: l10n.settingsLanguage,
              subtitle: l10n.settingsLanguageSelectSubtitle,
              value: settings.languageCode,
              options: [('es', 'Español'), ('en', 'English')],
              onChanged: (code) => settings.setLocale(Locale(code)),
            ),
            SettingsDropdownTile(
              icon: Icons.currency_exchange_rounded,
              title: l10n.settingsCurrency,
              subtitle: l10n.settingsCurrencySelectSubtitle,
              value: settings.currencySymbol,
              options: [
                for (final symbol in _currencies)
                  (symbol, _currencyName(symbol, l10n)),
              ],
              onChanged: settings.setCurrencySymbol,
            ),
            TimezonePickerTile(
              timezone: settings.timezone,
              onChanged: settings.setTimezone,
              onUseDevice: (value) =>
                  settings.setTimezone(value, followDevice: true),
            ),
          ],
        ),
        SettingsSectionHeader(title: l10n.preferencesCalendarSection),
        SettingsGroup(
          children: [
            SettingsDropdownTile(
              icon: Icons.flag_rounded,
              title: l10n.preferencesCountry,
              subtitle: l10n.preferencesCountrySubtitle,
              value: settings.preferences.countryCode,
              options: _countryOptions(l10n),
              onChanged: settings.setCountryCode,
            ),
            if (settings.preferences.countryCode == 'ES')
              SettingsDropdownTile(
                icon: Icons.map_outlined,
                title: l10n.holidayRegion,
                subtitle: l10n.holidayRegionSubtitle,
                value:
                    _spainRegions.any(
                      (region) =>
                          region.$1 == settings.preferences.holidayRegion,
                    )
                    ? settings.preferences.holidayRegion!
                    : '',
                options: [('', l10n.holidayRegionAllCountry), ..._spainRegions],
                onChanged: (value) =>
                    settings.setHolidayRegion(value.isEmpty ? null : value),
              ),
            SettingsSwitchTile(
              icon: Icons.celebration_rounded,
              title: l10n.preferencesShowHolidays,
              subtitle: l10n.preferencesShowHolidaysSubtitle,
              value: settings.preferences.showHolidays,
              onChanged: settings.setShowHolidays,
            ),
            if (settings.preferences.showHolidays)
              _HolidayColorTile(
                colorValue: settings.preferences.holidayColorValue,
                onChanged: settings.setHolidayColor,
              ),
          ],
        ),
        SettingsSectionHeader(title: l10n.settingsFormat),
        SettingsGroup(
          children: [
            SettingsDropdownTile(
              icon: Icons.view_week_rounded,
              title: l10n.settingsWeekStart,
              subtitle: l10n.settingsWeekStartSubtitle,
              value: settings.weekStart.toString(),
              options: [
                for (var day = DateTime.monday; day <= DateTime.sunday; day++)
                  (day.toString(), _weekdayName(day, l10n)),
              ],
              onChanged: (value) => settings.setWeekStart(int.parse(value)),
            ),
            SettingsDropdownTile(
              icon: Icons.calendar_today_outlined,
              title: l10n.settingsDateFormat,
              subtitle: l10n.settingsDateFormatSubtitle,
              value: settings.dateFormat,
              options: [
                ('dayFirst', l10n.settingsDateFormatDayFirst),
                ('monthFirst', l10n.settingsDateFormatMonthFirst),
                ('iso', l10n.settingsDateFormatIso),
              ],
              onChanged: settings.setDateFormat,
            ),
            SettingsSwitchTile(
              icon: Icons.schedule_rounded,
              title: l10n.settingsTime24h,
              subtitle: l10n.settingsTime24hSubtitle,
              value: settings.timeFormat24h,
              onChanged: settings.setTimeFormat24h,
            ),
            SettingsDropdownTile(
              icon: Icons.attach_money_rounded,
              title: l10n.settingsMoneySymbolPosition,
              subtitle: l10n.settingsMoneySymbolPositionSubtitle,
              value: settings.moneySymbolPosition,
              options: [
                ('before', l10n.settingsMoneySymbolBefore),
                ('after', l10n.settingsMoneySymbolAfter),
              ],
              onChanged: settings.setMoneySymbolPosition,
            ),
            SettingsDropdownTile(
              icon: Icons.percent_rounded,
              title: l10n.settingsMoneyDecimals,
              subtitle: l10n.settingsMoneyDecimalsSubtitle,
              value: settings.moneyDecimals.toString(),
              options: [
                for (var decimals = 0; decimals <= 4; decimals++)
                  (decimals.toString(), decimals.toString()),
              ],
              onChanged: (value) => settings.setMoneyDecimals(int.parse(value)),
            ),
          ],
        ),
      ],
    );
  }

  /// ISO 3166-2 codes used by Nager.Date for the Spanish autonomous
  /// communities and autonomous cities. Proper names are shown in both app
  /// languages; only the surrounding labels are localized.
  static const List<(String, String)> _spainRegions = [
    ('ES-AN', 'Andalucía'),
    ('ES-AR', 'Aragón'),
    ('ES-AS', 'Asturias'),
    ('ES-CB', 'Cantabria'),
    ('ES-CE', 'Ceuta'),
    ('ES-CL', 'Castilla y León'),
    ('ES-CM', 'Castilla-La Mancha'),
    ('ES-CN', 'Canarias'),
    ('ES-CT', 'Cataluña'),
    ('ES-EX', 'Extremadura'),
    ('ES-GA', 'Galicia'),
    ('ES-IB', 'Islas Baleares'),
    ('ES-MC', 'Murcia'),
    ('ES-MD', 'Madrid'),
    ('ES-ML', 'Melilla'),
    ('ES-NC', 'Navarra'),
    ('ES-PV', 'País Vasco'),
    ('ES-RI', 'La Rioja'),
    ('ES-VC', 'Comunidad Valenciana'),
  ];

  List<(String, String)> _countryOptions(AppLocalizations l10n) => [
    ('ES', l10n.countrySpain),
    ('MX', l10n.countryMexico),
    ('AR', l10n.countryArgentina),
    ('CO', l10n.countryColombia),
    ('CL', l10n.countryChile),
    ('PE', l10n.countryPeru),
    ('US', l10n.countryUnitedStates),
    ('GB', l10n.countryUnitedKingdom),
    ('FR', l10n.countryFrance),
    ('DE', l10n.countryGermany),
    ('IT', l10n.countryItaly),
    ('PT', l10n.countryPortugal),
    ('BR', l10n.countryBrazil),
  ];

  String _weekdayName(int weekday, AppLocalizations l10n) => switch (weekday) {
    DateTime.monday => l10n.weekdayMonday,
    DateTime.tuesday => l10n.weekdayTuesday,
    DateTime.wednesday => l10n.weekdayWednesday,
    DateTime.thursday => l10n.weekdayThursday,
    DateTime.friday => l10n.weekdayFriday,
    DateTime.saturday => l10n.weekdaySaturday,
    DateTime.sunday => l10n.weekdaySunday,
    _ => weekday.toString(),
  };

  String _currencyName(String symbol, AppLocalizations l10n) =>
      switch (symbol) {
        '\$' => l10n.currencyNameUSD,
        '€' => l10n.currencyNameEUR,
        '£' => l10n.currencyNameGBP,
        '¥' => l10n.currencyNameJPY,
        '₩' => l10n.currencyNameKRW,
        '₽' => l10n.currencyNameRUB,
        '₹' => l10n.currencyNameINR,
        'R\$' => l10n.currencyNameBRL,
        'MX\$' => l10n.currencyNameMXN,
        'S/.' => l10n.currencyNamePEN,
        _ => symbol,
      };
}

class _HolidayColorTile extends StatelessWidget {
  const _HolidayColorTile({required this.colorValue, required this.onChanged});

  final int colorValue;
  final ValueChanged<int> onChanged;

  static const List<int> _colors = [
    0xFFDC2626,
    0xFFEF4444,
    0xFFE91E63,
    0xFFF97316,
    0xFFF59E0B,
    0xFFEAB308,
    0xFF84CC16,
    0xFF22C55E,
    0xFF10B981,
    0xFF14B8A6,
    0xFF06B6D4,
    0xFF3B82F6,
    0xFF6366F1,
    0xFF8B5CF6,
    0xFFA855F7,
    0xFF7C3AED,
    0xFFEC4899,
    0xFF64748B,
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);

    return SettingsTile(
      icon: Icons.colorize_rounded,
      title: l10n.holidayColor,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              color: Color(colorValue),
              shape: BoxShape.circle,
              border: Border.all(color: colors.hairline),
            ),
          ),
          const SizedBox(width: 6),
          Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: colors.textTertiary,
          ),
        ],
      ),
      onTap: () => _showColorPicker(context),
    );
  }

  void _showColorPicker(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);

    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: colors.card,
        title: Text(
          l10n.holidayColor,
          style: TextStyle(color: colors.textPrimary),
        ),
        content: SingleChildScrollView(
          child: ColorChoicePicker(
            values: _colors,
            selectedValue: colorValue,
            size: 40,
            title: l10n.holidayColor,
            onChanged: (value) {
              onChanged(value);
              Navigator.pop(dialogContext);
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(
              l10n.cancel,
              style: TextStyle(color: colors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}
