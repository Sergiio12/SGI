// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../config/design/app_colors.dart';
import '../l10n/app_localizations.dart';
import '../services/places_api_service.dart';
import '../utils/external_launcher.dart';
import '../utils/notification_service_v2.dart';

class MapLocationPicker {
  static Future<MapLocationResult?> show(
    BuildContext context, {
    String initial = '',
    double? lat,
    double? lng,
  }) {
    final colors = BrainColors.of(context);
    return showModalBottomSheet<MapLocationResult>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => _MapLocationPickerSheet(
        initialLocation: initial,
        initialLat: lat,
        initialLng: lng,
      ),
    );
  }
}

class MapLocationResult {
  final String displayName;

  /// Name of the picked place, used to look up destination photos without
  /// including the street line of its postal address.
  final String photoQuery;
  final double? latitude;
  final double? longitude;

  MapLocationResult({
    required this.displayName,
    String? photoQuery,
    this.latitude,
    this.longitude,
  }) : photoQuery = (photoQuery?.trim().isNotEmpty ?? false)
           ? photoQuery!.trim()
           : displayName;
}

class _MapLocationPickerSheet extends StatefulWidget {
  final String initialLocation;
  final double? initialLat;
  final double? initialLng;

  const _MapLocationPickerSheet({
    this.initialLocation = '',
    this.initialLat,
    this.initialLng,
  });

  @override
  State<_MapLocationPickerSheet> createState() =>
      _MapLocationPickerSheetState();
}

class _MapLocationPickerSheetState extends State<_MapLocationPickerSheet> {
  final _searchController = TextEditingController();
  Timer? _debounceTimer;
  int _searchRequest = 0;
  int _reverseRequest = 0;
  List<PlaceResult> _results = [];
  bool _isSearching = false;
  bool _isGettingLocation = false;
  bool _hasSearched = false;
  bool _locationError = false;
  double? _selectedLat;
  double? _selectedLng;
  String _selectedAddress = '';
  String _selectedPhotoQuery = '';

  @override
  void initState() {
    super.initState();
    _searchController.text = widget.initialLocation;
    _selectedAddress = widget.initialLocation;
    _selectedPhotoQuery = widget.initialLocation;
    _selectedLat = widget.initialLat;
    _selectedLng = widget.initialLng;
    if (widget.initialLocation.isEmpty &&
        widget.initialLat != null &&
        widget.initialLng != null) {
      unawaited(
        _reverseGeocode(LatLng(widget.initialLat!, widget.initialLng!)),
      );
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _debounceTimer?.cancel();
    super.dispose();
  }

  void _onSearchChanged(String query) {
    _debounceTimer?.cancel();
    _reverseRequest++;
    // Typing a new query invalidates the place picked before: confirming
    // must not save the previous address (or its coordinates) with the new
    // text.
    if (query.trim() != _selectedAddress) {
      setState(() {
        _selectedAddress = '';
        _selectedPhotoQuery = '';
        _selectedLat = null;
        _selectedLng = null;
      });
    }
    final trimmed = query.trim();
    if (trimmed.length < 3) {
      _searchRequest++;
      setState(() {
        _results = [];
        _hasSearched = false;
        _locationError = false;
        _isSearching = false;
      });
      return;
    }
    // The place lookup is a public service with a one-request-per-second
    // policy. Do not search on every keystroke, and let PlacesApiService
    // serialize the actual calls.
    _debounceTimer = Timer(const Duration(milliseconds: 800), () {
      unawaited(_searchPlaces(trimmed));
    });
  }

  void _clearSearch() {
    _debounceTimer?.cancel();
    _searchRequest++;
    _reverseRequest++;
    _searchController.clear();
    setState(() {
      _results = [];
      _hasSearched = false;
      _locationError = false;
      _isSearching = false;
      _selectedAddress = '';
      _selectedPhotoQuery = '';
      _selectedLat = null;
      _selectedLng = null;
    });
  }

  Future<void> _searchPlaces(String query) async {
    if (query.trim().isEmpty) return;
    final request = ++_searchRequest;
    setState(() {
      _isSearching = true;
      _locationError = false;
    });

    try {
      final results = await PlacesApiService.searchPlaces(query);
      if (!mounted || request != _searchRequest) return;
      setState(() {
        _results = results;
        _hasSearched = true;
        _isSearching = false;
      });
    } catch (e) {
      if (!mounted || request != _searchRequest) return;
      setState(() {
        _results = [];
        _hasSearched = true;
        _isSearching = false;
        _locationError = true;
      });
    }
  }

  void _selectPlace(PlaceResult place) {
    _reverseRequest++;
    setState(() {
      _selectedLat = place.lat;
      _selectedLng = place.lon;
      _selectedAddress = place.displayName;
      _selectedPhotoQuery = place.photoQuery;
      _searchController.text = place.displayName;
      _results = [];
      _hasSearched = false;
    });
  }

  Future<void> _getCurrentLocation() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _isGettingLocation = true);

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (!mounted) return;
        showWarningDialog(l10n.mapGpsDisabled);
        setState(() => _isGettingLocation = false);
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          if (!mounted) return;
          showWarningDialog(l10n.mapPermissionDenied);
          setState(() => _isGettingLocation = false);
          return;
        }
      }
      if (permission == LocationPermission.deniedForever) {
        if (!mounted) return;
        showInfoDialog(l10n.mapPermissionDeniedForever);
        setState(() => _isGettingLocation = false);
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 15),
      );

      // The GPS fix can take up to 15 s; the picker may be long gone.
      if (!mounted) return;
      _debounceTimer?.cancel();
      _searchRequest++;
      setState(() {
        _selectedLat = pos.latitude;
        _selectedLng = pos.longitude;
        _selectedAddress = '';
        _selectedPhotoQuery = '';
        _results = [];
        _hasSearched = false;
        _locationError = false;
        _isSearching = false;
        _searchController.clear();
      });
      await _reverseGeocode(LatLng(pos.latitude, pos.longitude));
    } catch (e) {
      if (mounted) {
        showWarningDialog(l10n.mapLocationUnavailable);
      }
    }
    if (mounted) setState(() => _isGettingLocation = false);
  }

  Future<void> _reverseGeocode(LatLng pos) async {
    final request = ++_reverseRequest;
    final name = await PlacesApiService.reverseGeocode(pos.lat, pos.lng);
    if (!mounted ||
        request != _reverseRequest ||
        name == null ||
        name.isEmpty) {
      return;
    }
    setState(() {
      _selectedAddress = name;
      _selectedPhotoQuery = name;
      _searchController.text = name;
    });
  }

  void _confirmLocation() {
    if (_selectedAddress.isEmpty &&
        _selectedLat != null &&
        _selectedLng != null) {
      _selectedAddress =
          '${_selectedLat!.toStringAsFixed(4)}, ${_selectedLng!.toStringAsFixed(4)}';
      _selectedPhotoQuery = _selectedAddress;
    }
    if (_selectedAddress.isEmpty && _searchController.text.isNotEmpty) {
      _selectedAddress = _searchController.text;
      _selectedPhotoQuery = _selectedAddress;
    }
    if (_selectedAddress.isEmpty) return;
    Navigator.pop(
      context,
      MapLocationResult(
        displayName: _selectedAddress,
        photoQuery: _selectedPhotoQuery,
        latitude: _selectedLat,
        longitude: _selectedLng,
      ),
    );
  }

  Future<void> _openInMapsApp() async {
    double? lat = _selectedLat;
    double? lng = _selectedLng;
    if (lat == null) {
      try {
        final pos = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.low,
        );
        lat = pos.latitude;
        lng = pos.longitude;
      } catch (_) {
        lat = 40.4168;
        lng = -3.7038;
      }
    }

    final url = 'https://www.google.com/maps/search/?api=1&query=$lat,$lng';
    final launched = await launchExternalUri(Uri.parse(url));
    if (!launched && mounted) {
      showErrorDialog(AppLocalizations.of(context).aboutLinkFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    final hasCoords = _selectedLat != null && _selectedLng != null;
    final canConfirm =
        _selectedAddress.isNotEmpty || _searchController.text.trim().isNotEmpty;
    final screenHeight = MediaQuery.of(context).size.height;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: DraggableScrollableSheet(
          initialChildSize: 0.75,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          expand: false,
          builder: (context, scrollController) {
            return SingleChildScrollView(
              controller: scrollController,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: Column(
                      children: [
                        Center(
                          child: Container(
                            width: 36,
                            height: 4,
                            decoration: BoxDecoration(
                              color: colors.border,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Icon(
                              Icons.map_outlined,
                              size: 20,
                              color: colors.textPrimary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                l10n.mapSelectLocation,
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: colors.textPrimary,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: canConfirm ? _confirmLocation : null,
                              child: Text(
                                l10n.confirm,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: canConfirm
                                      ? colors.accentText
                                      : colors.textTertiary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          selectAllOnFocus: false,
                          textInputAction: TextInputAction.search,
                          onSubmitted: (_) => FocusScope.of(context).unfocus(),
                          controller: _searchController,
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 15,
                          ),
                          decoration: InputDecoration(
                            hintText: l10n.mapSearchHint,
                            hintStyle: TextStyle(color: colors.textTertiary),
                            prefixIcon: Icon(
                              Icons.search,
                              color: colors.textSecondary,
                            ),
                            suffixIcon: _searchController.text.isNotEmpty
                                ? IconButton(
                                    tooltip: l10n.clear,
                                    icon: Icon(
                                      Icons.clear,
                                      color: colors.textTertiary,
                                    ),
                                    onPressed: _clearSearch,
                                  )
                                : null,
                            filled: true,
                            fillColor: colors.card,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                          ),
                          onChanged: _onSearchChanged,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (hasCoords)
                    Semantics(
                      button: true,
                      child: GestureDetector(
                        onTap: _openInMapsApp,
                        child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 16),
                        height: (screenHeight * 0.3).clamp(180, 300),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: colors.border),
                        ),
                        child: Stack(
                          children: [
                            Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.map,
                                    size: 48,
                                    color: colors.textTertiary.withValues(
                                      alpha: 0.3,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    l10n.mapOpenInGoogleMaps,
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: colors.accentText,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if (_selectedAddress.isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 24,
                                      ),
                                      child: Text(
                                        _selectedAddress,
                                        textAlign: TextAlign.center,
                                        maxLines: 3,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: colors.textTertiary,
                                          height: 1.3,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            Positioned(
                              right: 10,
                              top: 10,
                              child: Semantics(
                                button: true,
                                label: AppLocalizations.of(context).myLocation,
                                child: GestureDetector(
                                  onTap: _isGettingLocation
                                      ? null
                                      : _getCurrentLocation,
                                  child: Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: colors.card,
                                      borderRadius: BorderRadius.circular(10),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(
                                            alpha: 0.2,
                                          ),
                                          blurRadius: 6,
                                        ),
                                      ],
                                    ),
                                    child: _isGettingLocation
                                        ? SizedBox(
                                            width: 22,
                                            height: 22,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2.5,
                                              color: colors.textPrimary,
                                            ),
                                          )
                                        : Icon(
                                            Icons.my_location,
                                            size: 22,
                                            color: colors.textPrimary,
                                          ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                  else
                    GestureDetector(
                      onTap: _isGettingLocation ? null : _getCurrentLocation,
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 16),
                        padding: const EdgeInsets.symmetric(vertical: 28),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: colors.border),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _isGettingLocation
                                ? SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color: colors.textPrimary,
                                    ),
                                  )
                                : Icon(
                                    Icons.my_location,
                                    size: 22,
                                    color: colors.textPrimary,
                                  ),
                            const SizedBox(width: 10),
                            Flexible(
                              child: Text(
                                _isGettingLocation
                                    ? l10n.mapGettingLocation
                                    : l10n.tripUseCurrentLocation,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: colors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                  _buildResultsList(),
                  const SizedBox(height: 24),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildResultsList() {
    final colors = BrainColors.of(context);
    final l10n = AppLocalizations.of(context);
    if (_isSearching) {
      return Semantics(
        label: l10n.loading,
        child: const Padding(
          padding: EdgeInsets.all(20),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }
    if (_locationError) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: colors.red.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Icon(Icons.cloud_off, size: 18, color: colors.red),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.mapConnectionError,
                  style: TextStyle(fontSize: 12, color: colors.textPrimary),
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (_results.isNotEmpty) {
      return ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.3,
        ),
        child: ListView.separated(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _results.length,
          separatorBuilder: (_, __) => Divider(height: 1, color: colors.border),
          itemBuilder: (context, index) {
            final place = _results[index];
            return ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.place_outlined, color: colors.textSecondary),
              title: Text(
                place.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: colors.textPrimary,
                ),
              ),
              subtitle: Text(
                place.displayName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: colors.textTertiary),
              ),
              onTap: () => _selectPlace(place),
            );
          },
        ),
      );
    }
    if (_hasSearched) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.search_off,
              size: 22,
              color: colors.textTertiary.withValues(alpha: 0.4),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                l10n.mapNoResultsHint,
                style: TextStyle(fontSize: 13, color: colors.textTertiary),
              ),
            ),
          ],
        ),
      );
    }
    return const SizedBox.shrink();
  }
}

class LatLng {
  final double lat;
  final double lng;

  LatLng(this.lat, this.lng);
}
