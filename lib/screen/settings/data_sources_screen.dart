// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/design/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/settings_provider.dart';
import '../../services/data_source_settings.dart';
import '../../services/security/secure_screen_service.dart';
import '../../utils/external_launcher.dart';
import '../../utils/notification_service_v2.dart';
// GamesApiSource vive en el mismo fichero que MediaApiSource.
import '../../widgets/fixed_messages.dart';
import '../../widgets/settings/settings.dart';

class DataSourcesScreen extends StatefulWidget {
  const DataSourcesScreen({super.key});

  @override
  State<DataSourcesScreen> createState() => _DataSourcesScreenState();
}

class _DataSourcesScreenState extends State<DataSourcesScreen> {
  late final TextEditingController _tmdbKey;
  late final TextEditingController _rawgKey;
  late final TextEditingController _googleBooksKey;
  late final TextEditingController _googlePlacesKey;
  late final TextEditingController _googleSearchKey;
  late final TextEditingController _googleSearchEngineId;
  bool _fallbackDismissed = false;
  bool _keysNoteDismissed = false;
  bool _attributionDismissed = false;
  bool _captureOverrideActive = false;
  bool _restoreSecureScreen = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_captureOverrideActive) return;
    _captureOverrideActive = true;
    _restoreSecureScreen = context.read<SettingsProvider>().secureScreen;
    // This informational screen is safe to screenshot; the privacy flag
    // must not block captures here.
    unawaited(SecureScreenService.allowCapture());
  }

  @override
  void initState() {
    super.initState();
    final sources = context.read<SettingsProvider>().dataSources;
    _tmdbKey = TextEditingController(text: sources.tmdbApiKey);
    _rawgKey = TextEditingController(text: sources.rawgApiKey);
    _googleBooksKey = TextEditingController(text: sources.googleBooksApiKey);
    _googlePlacesKey = TextEditingController(text: sources.googlePlacesApiKey);
    _googleSearchKey = TextEditingController(text: sources.googleSearchApiKey);
    _googleSearchEngineId = TextEditingController(
      text: sources.googleSearchEngineId,
    );
  }

  @override
  void dispose() {
    if (_captureOverrideActive) {
      _captureOverrideActive = false;
      unawaited(SecureScreenService.restoreCapture(_restoreSecureScreen));
    }
    _tmdbKey.dispose();
    _rawgKey.dispose();
    _googleBooksKey.dispose();
    _googlePlacesKey.dispose();
    _googleSearchKey.dispose();
    _googleSearchEngineId.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = context.watch<SettingsProvider>();
    final sources = settings.dataSources;
    if (!sources.hasMissingCredentials) _fallbackDismissed = false;

    return SettingsPage(
      title: l10n.settingsDataSources,
      children: [
        FixedMessageStack(
          messages: [
            if (sources.hasMissingCredentials && !_fallbackDismissed)
              FixedMessage(
                type: NotificationType.warning,
                title: l10n.dataSourcesFallbackTitle,
                message: l10n.dataSourcesFallbackNote,
                onClose: () => setState(() => _fallbackDismissed = true),
              ),
            if (!_keysNoteDismissed)
              FixedMessage(
                type: NotificationType.info,
                title: l10n.notificationTypeInfo,
                message: l10n.dataSourcesKeysNote,
                onClose: () => setState(() => _keysNoteDismissed = true),
              ),
            if (!_attributionDismissed)
              FixedMessage(
                type: NotificationType.info,
                title: l10n.notificationTypeInfo,
                message: l10n.dataSourcesAttribution,
                actionLabel: l10n.dataSourcesAttributionLink,
                onAction: () =>
                    launchExternalUri(Uri.parse('https://www.tvmaze.com')),
                onClose: () => setState(() => _attributionDismissed = true),
              ),
            if (sources.media == MediaApiSource.tmdb)
              FixedMessage(
                type: NotificationType.info,
                title: l10n.notificationTypeInfo,
                message: l10n.dataSourcesTmdbAttribution,
                actionLabel: l10n.dataSourcesTmdbAttributionLink,
                onAction: () =>
                    launchExternalUri(Uri.parse('https://www.themoviedb.org')),
              ),
          ],
        ),
        SettingsSectionHeader(title: l10n.dataSourcesMedia),
        SettingsGroup(
          children: [
            SettingsDropdownTile(
              icon: Icons.movie_outlined,
              title: l10n.dataSourcesMedia,
              subtitle: l10n.dataSourcesMediaSubtitle,
              value: sources.media.name,
              options: [
                (MediaApiSource.builtIn.name, l10n.dataSourcesBuiltIn),
                (MediaApiSource.tmdb.name, l10n.dataSourcesTmdb),
              ],
              onChanged: (value) => settings.setMediaApiSource(
                MediaApiSource.values.byName(value),
              ),
            ),
            if (sources.media == MediaApiSource.tmdb)
              _ApiKeyField(
                controller: _tmdbKey,
                icon: Icons.key_rounded,
                title: l10n.dataSourcesTmdbKey,
                hint: l10n.dataSourcesTmdbKeyHint,
                onChanged: settings.setTmdbApiKey,
              ),
          ],
        ),
        SettingsSectionHeader(title: l10n.dataSourcesGames),
        SettingsGroup(
          children: [
            SettingsDropdownTile(
              icon: Icons.sports_esports_outlined,
              title: l10n.dataSourcesGames,
              subtitle: l10n.dataSourcesGamesSubtitle,
              value: sources.games.name,
              options: [
                (GamesApiSource.cheapShark.name, l10n.dataSourcesCheapShark),
                (GamesApiSource.rawg.name, l10n.dataSourcesRawg),
              ],
              onChanged: (value) => settings.setGamesApiSource(
                GamesApiSource.values.byName(value),
              ),
            ),
            if (sources.games == GamesApiSource.rawg)
              _ApiKeyField(
                controller: _rawgKey,
                icon: Icons.key_rounded,
                title: l10n.dataSourcesRawgKey,
                hint: l10n.dataSourcesRawgKeyHint,
                onChanged: settings.setRawgApiKey,
              ),
          ],
        ),
        SettingsSectionHeader(title: l10n.dataSourcesBooks),
        SettingsGroup(
          children: [
            SettingsDropdownTile(
              icon: Icons.menu_book_outlined,
              title: l10n.dataSourcesBooks,
              subtitle: l10n.dataSourcesBooksSubtitle,
              value: sources.books.name,
              options: [
                (BooksApiSource.openLibrary.name, l10n.dataSourcesOpenLibrary),
                (BooksApiSource.googleBooks.name, l10n.dataSourcesGoogleBooks),
              ],
              onChanged: (value) => settings.setBooksApiSource(
                BooksApiSource.values.byName(value),
              ),
            ),
            if (sources.books == BooksApiSource.googleBooks)
              _ApiKeyField(
                controller: _googleBooksKey,
                icon: Icons.key_rounded,
                title: l10n.dataSourcesGoogleBooksKey,
                hint: l10n.dataSourcesGoogleBooksKeyHint,
                onChanged: settings.setGoogleBooksApiKey,
              ),
          ],
        ),
        SettingsSectionHeader(title: l10n.dataSourcesPlaces),
        SettingsGroup(
          children: [
            SettingsDropdownTile(
              icon: Icons.location_on_outlined,
              title: l10n.dataSourcesPlaces,
              subtitle: l10n.dataSourcesPlacesSubtitle,
              value: sources.places.name,
              options: [
                (PlacesApiSource.nominatim.name, l10n.dataSourcesNominatim),
                (
                  PlacesApiSource.googlePlaces.name,
                  l10n.dataSourcesGooglePlaces,
                ),
              ],
              onChanged: (value) => settings.setPlacesApiSource(
                PlacesApiSource.values.byName(value),
              ),
            ),
            if (sources.places == PlacesApiSource.googlePlaces)
              _ApiKeyField(
                controller: _googlePlacesKey,
                icon: Icons.key_rounded,
                title: l10n.dataSourcesGooglePlacesKey,
                hint: l10n.dataSourcesGooglePlacesKeyHint,
                onChanged: settings.setGooglePlacesApiKey,
              ),
          ],
        ),
        SettingsSectionHeader(title: l10n.dataSourcesPhotos),
        SettingsGroup(
          children: [
            SettingsDropdownTile(
              icon: Icons.photo_library_outlined,
              title: l10n.dataSourcesPhotos,
              subtitle: l10n.dataSourcesPhotosSubtitle,
              value: sources.photos.name,
              options: [
                (PhotosApiSource.wikimedia.name, l10n.dataSourcesWikimedia),
                (
                  PhotosApiSource.googleCustomSearch.name,
                  l10n.dataSourcesGoogleCustomSearch,
                ),
              ],
              onChanged: (value) => settings.setPhotosApiSource(
                PhotosApiSource.values.byName(value),
              ),
            ),
            if (sources.photos == PhotosApiSource.googleCustomSearch) ...[
              _ApiKeyField(
                controller: _googleSearchKey,
                icon: Icons.key_rounded,
                title: l10n.dataSourcesGoogleSearchKey,
                hint: l10n.dataSourcesGoogleSearchKeyHint,
                onChanged: settings.setGoogleSearchApiKey,
              ),
              _ApiKeyField(
                controller: _googleSearchEngineId,
                icon: Icons.manage_search_rounded,
                title: l10n.dataSourcesGoogleSearchEngineId,
                hint: l10n.dataSourcesGoogleSearchEngineIdHint,
                onChanged: settings.setGoogleSearchEngineId,
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _ApiKeyField extends StatefulWidget {
  final TextEditingController controller;
  final IconData icon;
  final String title;
  final String hint;
  final ValueChanged<String> onChanged;

  const _ApiKeyField({
    required this.controller,
    required this.icon,
    required this.title,
    required this.hint,
    required this.onChanged,
  });

  @override
  State<_ApiKeyField> createState() => _ApiKeyFieldState();
}

class _ApiKeyFieldState extends State<_ApiKeyField> {
  bool _obscured = true;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(widget.icon, size: 18, color: colors.textSecondary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                widget.title,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          selectAllOnFocus: false,
          controller: widget.controller,
          obscuringCharacter: '•',
          obscureText: _obscured,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.done,
          style: TextStyle(color: colors.textPrimary, fontSize: 14),
          decoration: InputDecoration(
            hintText: widget.hint,
            hintStyle: TextStyle(color: colors.textTertiary, fontSize: 12),
            filled: true,
            fillColor: colors.surface,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
            suffixIcon: IconButton(
              tooltip: _obscured ? l10n.showKey : l10n.hideKey,
              icon: Icon(
                _obscured
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                size: 19,
              ),
              color: colors.textTertiary,
              onPressed: () => setState(() => _obscured = !_obscured),
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: colors.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: colors.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: colors.accent, width: 1.5),
            ),
          ),
          onChanged: widget.onChanged,
        ),
      ],
    );
    if (SettingsGroup.isGrouped(context)) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        child: content,
      );
    }
    return SettingsCard(child: content);
  }
}
