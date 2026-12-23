// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/material.dart';

import '../../config/theme.dart';
import '../../l10n/app_localizations.dart';
import '../../services/app_permissions.dart';
import '../../services/changelog_service.dart';
import '../../services/media/image_cache_manager.dart';
import '../../services/notification_service.dart';
import '../../services/storage/engine/storage_engine.dart';
import '../../services/storage/settings_storage.dart';
import '../../utils/notification_service_v2.dart';
import '../../widgets/color_spectrum_picker.dart';
import '../../widgets/countdown_delete_dialog.dart';

const _onboardingKey = 'onboarding_completed_v2';
const _kThemeMode = 'theme_mode';
const _kAccentColor = 'accent_color';
const _kLanguageCode = 'language_code';
const _kCountryCode = 'country_code';
const _kCurrencySymbol = 'currency_symbol';

const _supportedCountryCodes = [
  'ES',
  'MX',
  'AR',
  'CO',
  'CL',
  'PE',
  'US',
  'GB',
  'FR',
  'DE',
  'IT',
  'PT',
  'BR',
];

/// First-run setup: language, region, permissions and appearance.
///
/// There is deliberately no welcome carousel or tutorial: the four pages are
/// the only setup the app needs before it can open.
class OnboardingScreen extends StatefulWidget {
  final VoidCallback onComplete;
  final StorageEngine? storageEngine;
  final bool hasPreviousStorage;

  const OnboardingScreen({
    super.key,
    required this.onComplete,
    this.storageEngine,
    this.hasPreviousStorage = false,
  });

  static Future<bool> isNeeded({StorageEngine? engine}) async {
    final target = engine ?? StorageEngine();
    await target.init();
    final settings = SettingsStorage(target);
    await settings.load();
    return !settings.getBool(_onboardingKey, defaultValue: false);
  }

  static Future<void> markCompleted({StorageEngine? engine}) async {
    final target = engine ?? StorageEngine();
    await target.init();
    final settings = SettingsStorage(target);
    await settings.load();
    await settings.setBool(_onboardingKey, true);
    final build = await ChangelogService.currentBuild();
    if (build > 0) {
      // A fresh install is not an update: it should not receive the whole
      // bundled changelog the first time the app is opened.
      await settings.setInt(ChangelogService.lastSeenBuildKey, build);
    }
  }

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with WidgetsBindingObserver {
  static const int _pageCount = 4;
  static const List<Color> _accentColors = [
    Color(0xFF9D4EDD),
    Color(0xFF3B82F6),
    Color(0xFF10B981),
    Color(0xFFF59E0B),
    Color(0xFFEF4444),
    Color(0xFFEC4899),
    Color(0xFF06B6D4),
  ];

  late final PageController _pageController;
  int _currentPage = 0;
  bool _isCompleting = false;
  late bool _showPreviousStorage;

  String _themeMode = 'dark';
  Color _selectedAccent = _accentColors.first;
  String _selectedLanguage = 'es';
  String _selectedCountry = 'ES';
  String _selectedCurrency = '€';

  AppPermissionStatus? _permissionStatus;
  bool _permissionBusy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final deviceLocale = WidgetsBinding.instance.platformDispatcher.locale;
    _selectedLanguage = deviceLocale.languageCode == 'en' ? 'en' : 'es';
    final deviceCountry = deviceLocale.countryCode?.toUpperCase();
    _selectedCountry = _supportedCountryCodes.contains(deviceCountry)
        ? deviceCountry!
        : 'ES';
    _selectedCurrency = _currencyForCountry(_selectedCountry);
    _showPreviousStorage = widget.hasPreviousStorage;
    _pageController = PageController();
    if (_showPreviousStorage) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_askAboutPreviousStorage());
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pageController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _currentPage == 2) {
      unawaited(_loadPermissions());
    }
  }

  AppLocalizations get _l => lookupAppLocalizations(Locale(_selectedLanguage));

  List<(String, String)> get _countryOptions => [
    ('ES', _l.countrySpain),
    ('MX', _l.countryMexico),
    ('AR', _l.countryArgentina),
    ('CO', _l.countryColombia),
    ('CL', _l.countryChile),
    ('PE', _l.countryPeru),
    ('US', _l.countryUnitedStates),
    ('GB', _l.countryUnitedKingdom),
    ('FR', _l.countryFrance),
    ('DE', _l.countryGermany),
    ('IT', _l.countryItaly),
    ('PT', _l.countryPortugal),
    ('BR', _l.countryBrazil),
  ];

  List<(String, String)> get _currencyOptions => [
    (r'$', _l.currencyNameUSD),
    ('€', _l.currencyNameEUR),
    ('£', _l.currencyNameGBP),
    ('¥', _l.currencyNameJPY),
    ('₩', _l.currencyNameKRW),
    ('₽', _l.currencyNameRUB),
    ('₹', _l.currencyNameINR),
    (r'R$', _l.currencyNameBRL),
    (r'MX$', _l.currencyNameMXN),
    ('S/.', _l.currencyNamePEN),
  ];

  static String _currencyForCountry(String countryCode) {
    switch (countryCode) {
      case 'ES':
      case 'FR':
      case 'DE':
      case 'IT':
      case 'PT':
        return '€';
      case 'GB':
        return '£';
      case 'MX':
        return r'MX$';
      case 'BR':
        return r'R$';
      case 'PE':
        return 'S/.';
      default:
        return r'$';
    }
  }

  Future<void> _askAboutPreviousStorage() async {
    final l10n = _l;
    final keep = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF18181B),
        title: Text(
          l10n.previousStorageTitle,
          style: const TextStyle(color: Colors.white),
        ),
        content: Text(
          l10n.previousStorageBody,
          style: TextStyle(color: Colors.white.withValues(alpha: 0.7)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.previousStorageDelete),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.previousStorageKeep),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (keep == true) {
      await _keepPreviousStorage();
    } else if (keep == false) {
      await _deletePreviousStorage();
    }
  }

  Future<void> _keepPreviousStorage() async {
    if (_isCompleting) return;
    setState(() => _isCompleting = true);
    try {
      final engine = widget.storageEngine ?? StorageEngine();
      await engine.init();
      await OnboardingScreen.markCompleted(engine: engine);
      widget.onComplete();
    } catch (_) {
      if (!mounted) return;
      setState(() => _isCompleting = false);
      showErrorDialog(_l.unexpectedError);
    }
  }

  Future<void> _deletePreviousStorage() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => CountdownDeleteDialog(
        title: _l.previousStorageDelete,
        message: _l.previousStorageDeleteWarning,
        confirmLabel: _l.permanentlyDelete,
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final engine = widget.storageEngine ?? StorageEngine();
      await engine.init();
      await engine.clearAll();
      // "Delete previous storage" also means the OS state derived from it:
      // pending reminders and remote cover images must not survive.
      try {
        await NotificationService.cancelAll();
      } catch (_) {
        // The data removal already succeeded; a missing notification plugin
        // must not turn it into a failure.
      }
      await SgiImageCache.clearAll();
      if (!mounted) return;
      setState(() => _showPreviousStorage = false);
    } catch (_) {
      if (mounted) showErrorDialog(_l.unexpectedError);
    }
  }

  Future<void> _loadPermissions() async {
    final status = await AppPermissions.refresh();
    if (!mounted) return;
    setState(() => _permissionStatus = status);
  }

  Future<void> _requestAllPermissions() async {
    if (_permissionBusy) return;
    setState(() => _permissionBusy = true);
    try {
      final status = await AppPermissions.requestAll();
      if (mounted) setState(() => _permissionStatus = status);
    } catch (_) {
      if (mounted) showErrorDialog(_l.permissionsError);
    } finally {
      if (mounted) setState(() => _permissionBusy = false);
    }
  }

  Future<void> _requestPermission(AppPermission permission) async {
    if (_permissionBusy) return;
    setState(() => _permissionBusy = true);
    try {
      final status = await AppPermissions.request(permission);
      if (mounted) setState(() => _permissionStatus = status);
    } catch (_) {
      if (mounted) showErrorDialog(_l.permissionsError);
    } finally {
      if (mounted) setState(() => _permissionBusy = false);
    }
  }

  void _nextPage() {
    if (_isCompleting) return;
    if (_currentPage < _pageCount - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 360),
        curve: Curves.easeOutCubic,
      );
    } else {
      unawaited(_complete());
    }
  }

  Future<void> _complete() async {
    if (_isCompleting) return;
    setState(() => _isCompleting = true);
    try {
      final engine = widget.storageEngine ?? StorageEngine();
      await engine.init();
      final settings = SettingsStorage(engine);
      await settings.load();
      final brightness = _themeMode == 'light'
          ? Brightness.light
          : _themeMode == 'system'
          ? WidgetsBinding.instance.platformDispatcher.platformBrightness
          : Brightness.dark;
      await settings.setString(_kThemeMode, _themeMode);
      await settings.setString(_kLanguageCode, _selectedLanguage);
      await settings.setString(_kCountryCode, _selectedCountry);
      await settings.setString(_kCurrencySymbol, _selectedCurrency);
      await settings.setInt(_kAccentColor, _selectedAccent.toARGB32());
      await OnboardingScreen.markCompleted(engine: engine);
      BrainTheme.updateBrightness(brightness);
      BrainTheme.updateAccentColor(_selectedAccent);
      widget.onComplete();
    } catch (_) {
      if (!mounted) return;
      setState(() => _isCompleting = false);
      showErrorDialog(_l.unexpectedError);
    }
  }

  void _selectTheme(String mode) {
    setState(() => _themeMode = mode);
    final brightness = mode == 'light'
        ? Brightness.light
        : mode == 'system'
        ? WidgetsBinding.instance.platformDispatcher.platformBrightness
        : Brightness.dark;
    BrainTheme.updateBrightness(brightness);
  }

  void _selectAccent(Color color) {
    setState(() => _selectedAccent = color);
    BrainTheme.updateAccentColor(color);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF09090B),
      body: SafeArea(
        child: Column(
          children: [
            _buildTopBar(),
            Expanded(
              child: PageView(
                controller: _pageController,
                onPageChanged: (index) {
                  setState(() => _currentPage = index);
                  if (index == 2) unawaited(_loadPermissions());
                },
                children: [
                  _buildLanguagePage(),
                  _buildRegionPage(),
                  _buildPermissionsPage(),
                  _buildPersonalizationPage(),
                ],
              ),
            ),
            _buildBottomBar(),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      child: Row(
        children: [
          Flexible(
            child: Text(
              'SGI',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: Colors.white.withValues(alpha: 0.92),
                letterSpacing: -0.5,
              ),
            ),
          ),
          const Spacer(),
          Flexible(
            child: Text(
              '${_currentPage + 1}/$_pageCount',
              textAlign: TextAlign.end,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.white.withValues(alpha: 0.55),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLanguagePage() {
    return _pageBody(
      icon: Icons.translate_rounded,
      title: _l.onboardingChooseLanguage,
      subtitle: _l.onboardingLanguageDesc,
      children: [
        Row(
          children: [
            Expanded(
              child: _ChoiceCard(
                label: _l.onboardingSpanish,
                selected: _selectedLanguage == 'es',
                accent: _selectedAccent,
                onTap: () => setState(() => _selectedLanguage = 'es'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _ChoiceCard(
                label: _l.onboardingEnglish,
                selected: _selectedLanguage == 'en',
                accent: _selectedAccent,
                onTap: () => setState(() => _selectedLanguage = 'en'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildRegionPage() {
    return _pageBody(
      icon: Icons.public_rounded,
      title: _l.onboardingRegionTitle,
      subtitle: _l.onboardingRegionDesc,
      children: [
        _GlassCard(
          child: Column(
            children: [
              _regionDropdown(
                label: _l.preferencesCountry,
                value: _selectedCountry,
                options: _countryOptions,
                onChanged: (countryCode) {
                  setState(() {
                    _selectedCountry = countryCode;
                    _selectedCurrency = _currencyForCountry(countryCode);
                  });
                },
              ),
              const SizedBox(height: 14),
              _regionDropdown(
                label: _l.settingsCurrency,
                value: _selectedCurrency,
                options: _currencyOptions,
                onChanged: (currency) =>
                    setState(() => _selectedCurrency = currency),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPermissionsPage() {
    final status = _permissionStatus;
    final permissions = AppPermissions.all;
    final granted = status == null
        ? 0
        : permissions.where(status.granted).length;
    return _pageBody(
      icon: Icons.verified_user_outlined,
      title: _l.permissionsTitle,
      subtitle: _l.permissionsHeroBody,
      children: [
        if (status == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Center(child: CircularProgressIndicator()),
          )
        else ...[
          _GlassCard(
            child: Column(
              children: [
                for (var index = 0; index < permissions.length; index++) ...[
                  _permissionRow(
                    permissions[index],
                    granted: status.granted(permissions[index]),
                  ),
                  if (index < permissions.length - 1)
                    Divider(
                      height: 18,
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _l.permissionsProgress(granted, permissions.length),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: Colors.white.withValues(alpha: 0.55),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _permissionBusy ? null : _requestAllPermissions,
              icon: _permissionBusy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.shield_outlined, size: 18),
              label: Text(_l.permissionsRequestAll),
              style: OutlinedButton.styleFrom(
                foregroundColor: _selectedAccent,
                side: BorderSide(color: _selectedAccent.withValues(alpha: 0.5)),
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _permissionRow(AppPermission permission, {required bool granted}) {
    final (icon, title, body) = switch (permission) {
      AppPermission.notifications => (
        Icons.notifications_active_outlined,
        _l.permissionsNotificationsTitle,
        _l.permissionsNotificationsBody,
      ),
      AppPermission.exactAlarms => (
        Icons.alarm_on_outlined,
        _l.permissionsExactAlarmsTitle,
        _l.permissionsExactAlarmsBody,
      ),
      AppPermission.location => (
        Icons.location_on_outlined,
        _l.permissionsLocationTitle,
        _l.permissionsLocationBody,
      ),
    };
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: _selectedAccent),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                body,
                style: TextStyle(
                  fontSize: 11,
                  height: 1.35,
                  color: Colors.white.withValues(alpha: 0.58),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        if (granted)
          Icon(Icons.check_circle_rounded, size: 20, color: _selectedAccent)
        else
          TextButton(
            onPressed: _permissionBusy
                ? null
                : () => _requestPermission(permission),
            child: Text(_l.permissionsAllow),
          ),
      ],
    );
  }

  Widget _buildPersonalizationPage() {
    return _pageBody(
      icon: Icons.palette_outlined,
      title: _l.onboardingLastTitle,
      subtitle: '',
      children: [
        _GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _l.onboardingAccentColor,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.white.withValues(alpha: 0.7),
                ),
              ),
              const SizedBox(height: 12),
              ColorChoicePicker(
                values: _accentColors.map((color) => color.toARGB32()).toList(),
                selectedValue: _selectedAccent.toARGB32(),
                size: 38,
                title: _l.onboardingAccentColor,
                onChanged: (value) => _selectAccent(Color(value)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _l.theme,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.white.withValues(alpha: 0.7),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _themeOption(
                    'light',
                    _l.themeLight,
                    Icons.light_mode_outlined,
                  ),
                  const SizedBox(width: 8),
                  _themeOption('dark', _l.themeDark, Icons.dark_mode_outlined),
                  const SizedBox(width: 8),
                  _themeOption(
                    'system',
                    _l.themeSystem,
                    Icons.settings_brightness_outlined,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _themeOption(String mode, String label, IconData icon) {
    final selected = _themeMode == mode;
    final accent = _selectedAccent;
    return Expanded(
      child: GestureDetector(
        onTap: () => _selectTheme(mode),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: selected
                ? accent.withValues(alpha: 0.15)
                : Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected
                  ? accent.withValues(alpha: 0.5)
                  : Colors.white.withValues(alpha: 0.08),
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                size: 22,
                color: selected ? accent : Colors.white.withValues(alpha: 0.5),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                  color: selected
                      ? accent
                      : Colors.white.withValues(alpha: 0.5),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pageBody({
    required IconData icon,
    required String title,
    required String subtitle,
    required List<Widget> children,
  }) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      child: Column(
        children: [
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [
                  _selectedAccent,
                  _selectedAccent.withValues(alpha: 0.55),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              boxShadow: [
                BoxShadow(
                  color: _selectedAccent.withValues(alpha: 0.28),
                  blurRadius: 30,
                ),
              ],
            ),
            child: Icon(icon, size: 40, color: Colors.white),
          ),
          const SizedBox(height: 22),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              letterSpacing: -0.4,
              height: 1.15,
            ),
          ),
          if (subtitle.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                color: Colors.white.withValues(alpha: 0.62),
                height: 1.5,
              ),
            ),
          ],
          const SizedBox(height: 24),
          ...children,
        ],
      ),
    );
  }

  Widget _regionDropdown({
    required String label,
    required String value,
    required List<(String, String)> options,
    required ValueChanged<String> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Colors.white.withValues(alpha: 0.7),
          ),
        ),
        const SizedBox(height: 7),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: value,
              isExpanded: true,
              menuMaxHeight: 320,
              dropdownColor: const Color(0xFF18181B),
              iconEnabledColor: _selectedAccent,
              style: const TextStyle(color: Colors.white, fontSize: 14),
              items: options
                  .map(
                    (option) => DropdownMenuItem<String>(
                      value: option.$1,
                      child: Text(option.$2, overflow: TextOverflow.ellipsis),
                    ),
                  )
                  .toList(),
              onChanged: (next) {
                if (next != null) onChanged(next);
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBottomBar() {
    final accent = _selectedAccent;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 26),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(_pageCount, (index) {
              final active = index == _currentPage;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 4),
                width: active ? 28 : 8,
                height: 8,
                decoration: BoxDecoration(
                  color: active ? accent : Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(4),
                ),
              );
            }),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 54,
            child: FilledButton(
              onPressed: _isCompleting ? null : _nextPage,
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: _isCompleting
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      _currentPage == _pageCount - 1
                          ? _l.onboardingStart
                          : _l.onboardingContinue,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChoiceCard extends StatelessWidget {
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  const _ChoiceCard({
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 18),
        decoration: BoxDecoration(
          color: selected
              ? accent.withValues(alpha: 0.15)
              : Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected
                ? accent.withValues(alpha: 0.55)
                : Colors.white.withValues(alpha: 0.08),
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 15,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
              color: selected ? accent : Colors.white.withValues(alpha: 0.6),
            ),
          ),
        ),
      ),
    );
  }
}

class _GlassCard extends StatelessWidget {
  final Widget child;

  const _GlassCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: child,
    );
  }
}
