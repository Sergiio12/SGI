// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import '../l10n/app_localizations.dart';
import '../models/event.dart';
import '../models/event_type_config.dart';

/// Localized wording of the event types the app ships with.
///
/// The seeded configs (`EventTypeConfig.fromBuiltIn`) keep a Spanish `name` and
/// `description`: they are written to storage on first run and identifying a
/// built-in by name would break for existing installs. What the user *reads*
/// comes from here instead, so an English session no longer shows
/// "Cumpleaños" in the calendar chips. Custom types keep the text the user
/// typed, which cannot be translated.
String eventTypeName(AppLocalizations l10n, EventType type) {
  switch (type) {
    case EventType.birthday:
      return l10n.eventTypeNameBirthday;
    case EventType.appointment:
      return l10n.eventTypeNameAppointment;
    case EventType.meeting:
      return l10n.eventTypeNameMeeting;
    case EventType.reminder:
      return l10n.eventTypeNameReminder;
    case EventType.personal:
      return l10n.eventTypeNamePersonal;
    case EventType.holiday:
      return l10n.eventTypeNameHoliday;
    case EventType.travel:
      return l10n.eventTypeNameTravel;
    case EventType.health:
      return l10n.eventTypeNameHealth;
    case EventType.social:
      return l10n.eventTypeNameSocial;
    case EventType.other:
      return l10n.eventTypeNameOther;
  }
}

String eventTypeDescription(AppLocalizations l10n, EventType type) {
  switch (type) {
    case EventType.birthday:
      return l10n.eventTypeDescBirthday;
    case EventType.appointment:
      return l10n.eventTypeDescAppointment;
    case EventType.meeting:
      return l10n.eventTypeDescMeeting;
    case EventType.reminder:
      return l10n.eventTypeDescReminder;
    case EventType.personal:
      return l10n.eventTypeDescPersonal;
    case EventType.holiday:
      return l10n.eventTypeDescHoliday;
    case EventType.travel:
      return l10n.eventTypeDescTravel;
    case EventType.health:
      return l10n.eventTypeDescHealth;
    case EventType.social:
      return l10n.eventTypeDescSocial;
    case EventType.other:
      return l10n.eventTypeDescOther;
  }
}

/// Name to render for [config]: the localized one for the built-in types, the
/// stored one for the types the user created or renamed.
String eventTypeDisplayName(AppLocalizations l10n, EventTypeConfig config) {
  final type = config.builtInType;
  if (type == null) return config.name;
  final seeded = EventTypeConfig.seededName(type);
  if (config.name.isNotEmpty && config.name != seeded) return config.name;
  return eventTypeName(l10n, type);
}

String eventTypeDisplayDescription(
    AppLocalizations l10n, EventTypeConfig config) {
  final type = config.builtInType;
  if (type == null) return config.description;
  if (config.description.isEmpty) return eventTypeDescription(l10n, type);
  final seeded = EventTypeConfig.seededDescription(type);
  if (config.description != seeded) return config.description;
  return eventTypeDescription(l10n, type);
}

extension EventTypeLocalization on EventType {
  /// Localized name of this type (the model's `label` is Spanish only).
  String labelOf(AppLocalizations l10n) => eventTypeName(l10n, this);
}
