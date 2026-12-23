// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';

import '../../services/media/image_cache_manager.dart';
import 'package:flutter/material.dart';

import '../../config/design/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../../models/trip.dart';
import '../../services/places_api_service.dart';
import '../../utils/external_launcher.dart';
import '../../utils/notification_service_v2.dart';
import '../../utils/haptic_helper.dart';
import '../../utils/format_prefs.dart';
import '../../widgets/app_text_form_field.dart';
import '../../widgets/field_error_text.dart';
import '../../widgets/map_location_picker.dart';
import '../../utils/app_pickers.dart';

class TripFormSheet extends StatefulWidget {
  final Trip? trip;

  const TripFormSheet({super.key, this.trip});

  static Future<Trip?> show(BuildContext context, {Trip? trip}) {
    return showModalBottomSheet<Trip>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: BrainColors.of(context).surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => TripFormSheet(trip: trip),
    );
  }

  @override
  State<TripFormSheet> createState() => _TripFormSheetState();
}

class _TripFormSnapshot {
  final String title;
  final String destination;
  final String desc;
  final String notes;
  final String companion;
  final TripStatus status;
  final DateTime? startDate;
  final DateTime? endDate;
  final int? rating;
  final double? latitude;
  final double? longitude;
  final List<String> photos;

  const _TripFormSnapshot({
    required this.title,
    required this.destination,
    required this.desc,
    required this.notes,
    required this.companion,
    required this.status,
    required this.startDate,
    required this.endDate,
    required this.rating,
    required this.latitude,
    required this.longitude,
    required this.photos,
  });

  static bool _listEq(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  bool operator ==(Object other) =>
      other is _TripFormSnapshot &&
      other.title == title &&
      other.destination == destination &&
      other.desc == desc &&
      other.notes == notes &&
      other.companion == companion &&
      other.status == status &&
      other.startDate == startDate &&
      other.endDate == endDate &&
      other.rating == rating &&
      other.latitude == latitude &&
      other.longitude == longitude &&
      _listEq(other.photos, photos);

  @override
  int get hashCode => Object.hash(
    title,
    destination,
    desc,
    notes,
    companion,
    status,
    startDate,
    endDate,
    rating,
    latitude,
    longitude,
    photos.length,
  );
}

class _TripFormSheetState extends State<TripFormSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleFocus = FocusNode();
  late TextEditingController _titleCtrl;
  late TextEditingController _destinationCtrl;
  late TextEditingController _descriptionCtrl;
  late TextEditingController _notesCtrl;
  late TextEditingController _companionCtrl;

  late TripStatus _status;
  DateTime? _startDate;
  DateTime? _endDate;
  String? _dateError;
  final GlobalKey _dateFieldKey = GlobalKey();
  int? _rating;
  double? _latitude;
  double? _longitude;
  String? _pickedDestination;
  List<String> _photos = [];
  _TripFormSnapshot? _initialSnapshot;
  bool _lastDirty = false;

  _TripFormSnapshot get _currentSnapshot => _TripFormSnapshot(
    title: _titleCtrl.text,
    destination: _destinationCtrl.text,
    desc: _descriptionCtrl.text,
    notes: _notesCtrl.text,
    companion: _companionCtrl.text,
    status: _status,
    startDate: _startDate,
    endDate: _endDate,
    rating: _rating,
    latitude: _latitude,
    longitude: _longitude,
    photos: List.of(_photos),
  );

  bool get _hasUnsavedChanges =>
      _initialSnapshot != null && _currentSnapshot != _initialSnapshot;

  void _onFieldChanged() {
    final dirty = _hasUnsavedChanges;
    // Rebuild on every keystroke while dirty: _lastDirty can go stale when a
    // non-text control reverts the form to clean without any typing.
    if (dirty || _lastDirty) {
      _lastDirty = dirty;
      setState(() {});
    }
  }

  bool _isLoadingPhotos = false;
  bool _isLoadingMorePhotos = false;
  int _photoLoadCount = 0;
  int _photoToken = 0;
  String _photoQuery = '';

  bool get isEditing => widget.trip != null;

  @override
  void initState() {
    super.initState();
    final t = widget.trip;
    _titleCtrl = TextEditingController(text: t?.title ?? '');
    _destinationCtrl = TextEditingController(text: t?.destination ?? '');
    _descriptionCtrl = TextEditingController(text: t?.description ?? '');
    _notesCtrl = TextEditingController(text: t?.notes ?? '');
    _companionCtrl = TextEditingController(text: t?.companion ?? '');
    _status = t?.status ?? TripStatus.pending;
    _startDate = t?.startDate;
    _endDate = t?.endDate;
    _rating = t?.rating;
    _latitude = t?.latitude;
    _longitude = t?.longitude;
    _pickedDestination = t?.destination;
    _photos = List.from(t?.photos ?? []);
    if (_photos.isEmpty &&
        t?.destination != null &&
        t!.destination.isNotEmpty) {
      unawaited(_loadPhotos(t.destination));
    }
    for (final c in [
      _titleCtrl,
      _destinationCtrl,
      _descriptionCtrl,
      _notesCtrl,
      _companionCtrl,
    ]) {
      c.addListener(_onFieldChanged);
    }
    _destinationCtrl.addListener(_onDestinationChanged);
    _initialSnapshot = _currentSnapshot;
  }

  /// Typing a different destination by hand invalidates the coordinates
  /// picked earlier: keeping them would save a map marker that no longer
  /// matches the text.
  void _onDestinationChanged() {
    if (_destinationCtrl.text.trim() == (_pickedDestination ?? '').trim()) {
      return;
    }
    if (_latitude == null && _longitude == null) return;
    setState(() {
      _latitude = null;
      _longitude = null;
    });
  }

  @override
  void dispose() {
    _titleFocus.dispose();
    _titleCtrl.dispose();
    _destinationCtrl.dispose();
    _descriptionCtrl.dispose();
    _notesCtrl.dispose();
    _companionCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickLocation() async {
    final result = await MapLocationPicker.show(
      context,
      initial: _destinationCtrl.text,
      lat: _latitude,
      lng: _longitude,
    );
    if (result != null && mounted) {
      _pickedDestination = result.displayName;
      _destinationCtrl.text = result.displayName;
      setState(() {
        _latitude = result.latitude;
        _longitude = result.longitude;
      });
      if (result.displayName.isNotEmpty) {
        unawaited(_loadPhotos(result.photoQuery));
      }
    }
  }

  Future<void> _loadPhotos(String query) async {
    final token = ++_photoToken;
    _photoQuery = query.trim();
    setState(() {
      _isLoadingPhotos = true;
      _isLoadingMorePhotos = false;
      _photoLoadCount = 0;
    });
    final photos = await PlacesApiService.searchPlacePhotos(query, count: 6);
    if (!mounted || token != _photoToken) return;
    setState(() {
      _photos = photos;
      _isLoadingPhotos = false;
    });
  }

  Future<void> _loadMorePhotos() async {
    if (_isLoadingMorePhotos || _photoQuery.isEmpty) return;
    final token = _photoToken;
    setState(() => _isLoadingMorePhotos = true);
    _photoLoadCount++;

    final start = (_photoLoadCount * 6) + 1;
    final more = await PlacesApiService.searchPlacePhotos(
      _photoQuery,
      count: 6,
      start: start,
    );

    if (!mounted || token != _photoToken) return;
    setState(() {
      for (final url in more) {
        if (!_photos.contains(url)) {
          _photos.add(url);
        }
      }
      _isLoadingMorePhotos = false;
    });
  }

  Future<void> _openInMaps() async {
    if (_latitude == null || _longitude == null) return;
    final url = PlacesApiService.getMapsUrl(_latitude!, _longitude!);
    final launched = await launchExternalUri(Uri.parse(url));
    if (!launched && mounted) {
      showErrorDialog(AppLocalizations.of(context).aboutLinkFailed);
    }
  }

  Future<void> _searchMorePhotos() async {
    var query = _photoQuery.isNotEmpty
        ? _photoQuery
        : _destinationCtrl.text.trim();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) {
        final dlgColors = BrainColors.of(ctx);
        final l10n = AppLocalizations.of(ctx);
        return AlertDialog(
          backgroundColor: dlgColors.card,
          title: Text(
            l10n.tripSearchPhotos,
            style: TextStyle(color: dlgColors.textPrimary),
          ),
          content: TextFormField(
            selectAllOnFocus: false,
            initialValue: query,
            textInputAction: TextInputAction.search,
            autofocus: true,
            style: TextStyle(color: dlgColors.textPrimary),
            decoration: InputDecoration(
              hintText: l10n.tripSearchPhotosHint,
              hintStyle: TextStyle(color: dlgColors.textTertiary),
              filled: true,
              fillColor: dlgColors.card,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
            onChanged: (value) => query = value,
            onFieldSubmitted: (value) => Navigator.pop(ctx, value.trim()),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                l10n.cancel,
                style: TextStyle(color: dlgColors.textSecondary),
              ),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, query.trim()),
              child: Text(l10n.search),
            ),
          ],
        );
      },
    );
    if (result != null && result.isNotEmpty && mounted) {
      unawaited(_loadPhotos(result));
    }
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) {
      _titleFocus.requestFocus();
      return;
    }
    if (_startDate != null &&
        _endDate != null &&
        _endDate!.isBefore(_startDate!)) {
      setState(
        () => _dateError = AppLocalizations.of(context).tripDateRangeInvalid,
      );
      revealValidationError(_dateFieldKey);
      return;
    }
    HapticHelper.selection();

    final trip = Trip(
      id: widget.trip?.id ?? '',
      title: _titleCtrl.text.trim(),
      description: _descriptionCtrl.text.trim(),
      destination: _destinationCtrl.text.trim(),
      latitude: _latitude,
      longitude: _longitude,
      startDate: _startDate,
      endDate: _endDate,
      status: _status,
      photos: _photos,
      notes: _notesCtrl.text.trim(),
      companion: _companionCtrl.text.trim().isEmpty
          ? null
          : _companionCtrl.text.trim(),
      rating: _rating,
      isArchived: widget.trip?.isArchived ?? false,
      tags: widget.trip?.tags ?? const [],
      isFavorite: widget.trip?.isFavorite ?? false,
      isDeleted: widget.trip?.isDeleted ?? false,
      createdAt: widget.trip?.createdAt ?? DateTime.now(),
      updatedAt: DateTime.now(),
    );
    _initialSnapshot = _currentSnapshot;
    Navigator.pop(context, trip);
  }

  Future<bool> _onWillPop() async {
    if (!_hasUnsavedChanges) return true;
    final colors = BrainColors.of(context);
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.card,
        title: Text(AppLocalizations.of(ctx).discardTitle),
        content: Text(AppLocalizations.of(ctx).discardContent),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AppLocalizations.of(ctx).cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: colors.red,
              foregroundColor: BrainColors.readableOn(colors.red),
            ),
            child: Text(AppLocalizations.of(ctx).discard),
          ),
        ],
      ),
    );
    return result == true;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    // Keep the cover-photo label inside the strip at the largest text scale.
    final photoStripHeight = 94 + MediaQuery.textScalerOf(context).scale(14);

    return PopScope(
      canPop: !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final shouldPop = await _onWillPop();
        if (shouldPop && context.mounted) Navigator.pop(context);
      },
      child: DraggableScrollableSheet(
        initialChildSize: 0.85,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (context, scrollController) {
          // `useSafeArea` only keeps the sheet away from the top and sides;
          // the form itself must also clear the bottom system inset.
          return SingleChildScrollView(
            controller: scrollController,
            padding: EdgeInsets.fromLTRB(
              20,
              12,
              20,
              32 + MediaQuery.paddingOf(context).bottom,
            ),
            child: Form(
              key: _formKey,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: colors.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: colors.accent.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.flight_takeoff,
                          size: 20,
                          color: colors.accent,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          isEditing ? l10n.editTrip : l10n.createTrip,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        tooltip: l10n.cancel,
                        icon: Icon(
                          Icons.close_rounded,
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  AppTextFormField(
                    textInputAction: TextInputAction.next,
                    controller: _titleCtrl,
                    focusNode: _titleFocus,
                    style: TextStyle(color: colors.textPrimary, fontSize: 15),
                    decoration: _inputDecoration(
                      l10n.trip,
                      Icons.flight_takeoff,
                    ),
                    validator: (v) =>
                        v?.trim().isEmpty == true ? l10n.titleRequired : null,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    selectAllOnFocus: false,
                    textInputAction: TextInputAction.next,
                    controller: _destinationCtrl,
                    style: TextStyle(color: colors.textPrimary, fontSize: 15),
                    decoration: _inputDecoration(
                      l10n.tripDestinationHint,
                      Icons.location_on_outlined,
                      suffix: IconButton(
                        tooltip: l10n.search,
                        icon: Icon(
                          Icons.search,
                          size: 20,
                          color: colors.accent,
                        ),
                        onPressed: _pickLocation,
                      ),
                    ),
                  ),
                  if (_isLoadingPhotos)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: colors.textTertiary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            l10n.tripSearchingPhotos,
                            style: TextStyle(
                              fontSize: 12,
                              color: colors.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (!_isLoadingPhotos &&
                      _photos.isEmpty &&
                      _destinationCtrl.text.trim().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(
                        children: [
                          Icon(
                            Icons.photo_library_outlined,
                            size: 16,
                            color: colors.textTertiary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              l10n.tripPhotosEmpty,
                              style: TextStyle(
                                fontSize: 12,
                                color: colors.textTertiary,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () =>
                                _loadPhotos(_destinationCtrl.text.trim()),
                            child: Text(
                              l10n.retry,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (_photos.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            AppLocalizations.of(context).photos,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: colors.textSecondary,
                            ),
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: l10n.tripSearchMore,
                          onPressed: _searchMorePhotos,
                          visualDensity: VisualDensity.compact,
                          icon: Icon(
                            Icons.search,
                            size: 18,
                            color: colors.accentText,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: photoStripHeight,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _photos.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (_, i) {
                          final selected = i == 0;
                          return GestureDetector(
                            onTap: () {
                              final url = _photos.removeAt(i);
                              _photos.insert(0, url);
                              setState(() {});
                            },
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Stack(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: ExcludeSemantics(
                                        child: CachedNetworkImage(
                                          cacheManager: SgiImageCache.manager,
                                          imageUrl: _photos[i],
                                          width: 120,
                                          height: 90,
                                          fit: BoxFit.cover,
                                          placeholder: (_, __) => Container(
                                            width: 120,
                                            height: 90,
                                            color: colors.card,
                                            child: Center(
                                              child: SizedBox(
                                                width: 16,
                                                height: 16,
                                                child:
                                                    CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                      color:
                                                          colors.textTertiary,
                                                    ),
                                              ),
                                            ),
                                          ),
                                          errorWidget: (_, __, ___) =>
                                              Container(
                                                width: 120,
                                                height: 90,
                                                color: colors.card,
                                                child: Icon(
                                                  Icons.broken_image,
                                                  size: 24,
                                                  color: colors.textTertiary,
                                                ),
                                              ),
                                        ),
                                      ),
                                    ),
                                    if (selected)
                                      Positioned(
                                        top: 4,
                                        right: 4,
                                        child: Container(
                                          padding: const EdgeInsets.all(3),
                                          decoration: BoxDecoration(
                                            color: colors.accent,
                                            shape: BoxShape.circle,
                                          ),
                                          child: Icon(
                                            Icons.check,
                                            size: 12,
                                            color: colors.onAccent,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                if (selected)
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      top: 4,
                                      left: 4,
                                    ),
                                    child: Text(
                                      AppLocalizations.of(context).coverPhoto,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: colors.accentText,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    if (_photos.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: SizedBox(
                          width: double.infinity,
                          child: _isLoadingMorePhotos
                              ? Semantics(
                                  label: l10n.loading,
                                  child: Center(
                                    child: SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: colors.textTertiary,
                                      ),
                                    ),
                                  ),
                                )
                              : OutlinedButton.icon(
                                  onPressed: _loadMorePhotos,
                                  icon: Icon(
                                    Icons.add_a_photo_outlined,
                                    size: 16,
                                  ),
                                  label: Text(
                                    l10n.tripLoadMorePhotos,
                                    style: TextStyle(fontSize: 13),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: colors.accentText,
                                    side: BorderSide(
                                      color: colors.accent.withValues(
                                        alpha: 0.3,
                                      ),
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                    ),
                                  ),
                                ),
                        ),
                      ),
                  ],
                  if (_latitude != null && _longitude != null) ...[
                    const SizedBox(height: 8),
                    GestureDetector(
                      onTap: _openInMaps,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: colors.card,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: colors.accent.withValues(alpha: 0.2),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.map, size: 16, color: colors.accent),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                l10n.tripViewOnGoogleMaps,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: colors.accentText,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.open_in_new,
                              size: 14,
                              color: colors.accent,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  KeyedSubtree(
                    key: _dateFieldKey,
                    child: Row(
                      children: [
                        Expanded(
                          child: _DateField(
                            label: l10n.tripStartDate,
                            value: _startDate,
                            icon: Icons.calendar_today,
                            hasError: _dateError != null,
                            onChanged: (d) => setState(() {
                              _startDate = d;
                              _dateError = null;
                            }),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _DateField(
                            label: l10n.tripEndDate,
                            value: _endDate,
                            icon: Icons.calendar_today,
                            hasError: _dateError != null,
                            onChanged: (d) => setState(() {
                              _endDate = d;
                              _dateError = null;
                            }),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_dateError != null) ...[
                    const SizedBox(height: 6),
                    fieldErrorText(context, _dateError)!,
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    selectAllOnFocus: false,
                    controller: _companionCtrl,
                    style: TextStyle(color: colors.textPrimary, fontSize: 15),
                    decoration: _inputDecoration(
                      l10n.tripCompanion,
                      Icons.people_outline,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    selectAllOnFocus: false,
                    controller: _descriptionCtrl,
                    style: TextStyle(color: colors.textPrimary, fontSize: 15),
                    decoration: _inputDecoration(
                      l10n.description,
                      Icons.description_outlined,
                    ),
                    maxLines: 3,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    selectAllOnFocus: false,
                    controller: _notesCtrl,
                    style: TextStyle(color: colors.textPrimary, fontSize: 15),
                    decoration: _inputDecoration(
                      l10n.tripNotes,
                      Icons.notes_rounded,
                    ),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '${l10n.tripRating}: ',
                        style: TextStyle(
                          fontSize: 14,
                          color: colors.textSecondary,
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: List.generate(5, (i) {
                          final filled = i < (_rating ?? 0);
                          return Semantics(
                            button: true,
                            label: AppLocalizations.of(context).ratingLabel,
                            child: GestureDetector(
                              onTap: () => setState(
                                () => _rating = filled ? null : i + 1,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.only(right: 2),
                                child: Icon(
                                  filled ? Icons.star : Icons.star_border,
                                  color: filled
                                      ? Colors.amber
                                      : colors.textTertiary,
                                  size: 28,
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // "Estado:" plus three chips do not fit in one line on a phone,
                  // and English labels are longer than the Spanish ones.
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '${l10n.status}: ',
                        style: TextStyle(
                          fontSize: 14,
                          color: colors.textSecondary,
                        ),
                      ),
                      _StatusChip(
                        label: l10n.tripStatusPending,
                        selected: _status == TripStatus.pending,
                        color: Colors.orange,
                        onTap: () =>
                            setState(() => _status = TripStatus.pending),
                      ),
                      _StatusChip(
                        label: l10n.tripStatusInProgress,
                        selected: _status == TripStatus.inProgress,
                        color: colors.blue,
                        onTap: () =>
                            setState(() => _status = TripStatus.inProgress),
                      ),
                      _StatusChip(
                        label: l10n.tripStatusCompleted,
                        selected: _status == TripStatus.completed,
                        color: colors.green,
                        onTap: () =>
                            setState(() => _status = TripStatus.completed),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(l10n.cancel),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: FilledButton(
                          onPressed: _submit,
                          style: FilledButton.styleFrom(
                            backgroundColor: colors.accent,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            isEditing ? l10n.save : l10n.createTrip,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  InputDecoration _inputDecoration(
    String label,
    IconData icon, {
    Widget? suffix,
  }) {
    final colors = BrainColors.of(context);
    return InputDecoration(
      hintText: label,
      hintStyle: TextStyle(color: colors.textTertiary),
      prefixIcon: Icon(icon, size: 18, color: colors.textSecondary),
      suffixIcon: suffix,
      filled: true,
      fillColor: colors.card,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    );
  }
}

class _DateField extends StatelessWidget {
  final String label;
  final DateTime? value;
  final IconData icon;
  final ValueChanged<DateTime?> onChanged;
  final bool hasError;

  const _DateField({
    required this.label,
    this.value,
    required this.icon,
    required this.onChanged,
    this.hasError = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return GestureDetector(
      onTap: () async {
        final date = await showAppDateTimePicker(
          context: context,
          initialDate: value ?? DateTime.now(),
          firstDate: DateTime(2020),
          lastDate: DateTime(2035),
          builder: (_, child) => Theme(
            data: Theme.of(context).copyWith(
              colorScheme: ColorScheme.dark(
                primary: colors.accent,
                surface: colors.card,
              ),
            ),
            child: child!,
          ),
        );
        if (date != null) onChanged(date);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(12),
          border: hasError
              ? Border.all(color: BrainColors.validationError)
              : null,
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: colors.textSecondary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                value != null ? FormatPrefs.formatDate(value!) : label,
                style: TextStyle(
                  fontSize: 13,
                  color: value != null
                      ? colors.textPrimary
                      : colors.textTertiary,
                ),
              ),
            ),
            if (value != null)
              Semantics(
                button: true,
                label: AppLocalizations.of(context).clear,
                child: GestureDetector(
                  onTap: () => onChanged(null),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Icon(
                      Icons.close,
                      size: 14,
                      color: colors.textTertiary,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  const _StatusChip({
    required this.label,
    this.selected = false,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.15) : colors.card,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? color : colors.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: selected ? color : colors.textTertiary,
          ),
        ),
      ),
    );
  }
}
