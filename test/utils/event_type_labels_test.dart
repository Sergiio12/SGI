// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/l10n/app_localizations.dart';
import 'package:second_brain/models/event.dart';
import 'package:second_brain/models/event_type_config.dart';
import 'package:second_brain/utils/event_type_labels.dart';

/// The built-in event types are seeded in Spanish because their `name` is
/// written to storage on first launch. What the user reads must follow the
/// language selected in Settings, while a type the user renamed keeps the
/// name they typed.
void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final es = lookupAppLocalizations(const Locale('es'));

  group('eventTypeName', () {
    test('translates every built-in type', () {
      for (final type in EventType.values) {
        expect(eventTypeName(en, type), isNotEmpty, reason: '$type');
        expect(eventTypeName(es, type), isNotEmpty, reason: '$type');
      }
      expect(eventTypeName(en, EventType.birthday), 'Birthday');
      expect(eventTypeName(es, EventType.birthday), 'Cumpleaños');
      expect(eventTypeName(en, EventType.other), 'Other');
    });

    test('is not a copy of the Spanish wording', () {
      // "Personal" and "Social" are spelled the same in English and Spanish,
      // so they are legitimately identical and cannot prove a missing
      // translation. Every other built-in must read differently per language.
      const sharedWording = {EventType.personal, EventType.social};
      for (final type in EventType.values) {
        if (sharedWording.contains(type)) continue;
        expect(eventTypeName(en, type), isNot(eventTypeName(es, type)),
            reason: '$type is identical in both languages');
      }
    });

    test('the model label matches the Spanish wording of the seeded types', () {
      for (final type in EventType.values) {
        expect(eventTypeName(es, type), type.label,
            reason: '$type: the ARB and the model drifted apart');
      }
    });
  });

  group('eventTypeDisplayName', () {
    test('prefers the localized name of an untouched built-in', () {
      final seeded = EventTypeConfig.fromBuiltIn(EventType.birthday);
      expect(seeded.name, 'Cumpleaños');
      expect(eventTypeDisplayName(en, seeded), 'Birthday');
      expect(eventTypeDisplayName(es, seeded), 'Cumpleaños');
    });

    test('keeps the name the user gave to a built-in type', () {
      final renamed =
          EventTypeConfig.fromBuiltIn(EventType.meeting).copyWith(name: 'Dailies');
      expect(eventTypeDisplayName(en, renamed), 'Dailies');
      expect(eventTypeDisplayName(es, renamed), 'Dailies');
    });

    test('keeps the name of a custom type in any language', () {
      const custom = EventTypeConfig(id: 'c1', name: 'Dog walks');
      expect(eventTypeDisplayName(en, custom), 'Dog walks');
      expect(eventTypeDisplayName(es, custom), 'Dog walks');
    });
  });

  group('eventTypeDisplayDescription', () {
    test('translates the description of an untouched built-in', () {
      final seeded = EventTypeConfig.fromBuiltIn(EventType.travel);
      expect(eventTypeDisplayDescription(en, seeded),
          isNot(eventTypeDisplayDescription(es, seeded)));
      expect(eventTypeDisplayDescription(es, seeded), 'Viajes y desplazamientos');
    });

    test('keeps an edited description', () {
      final edited = EventTypeConfig.fromBuiltIn(EventType.travel)
          .copyWith(description: 'Flights and hotels');
      expect(eventTypeDisplayDescription(en, edited), 'Flights and hotels');
    });

    test('falls back to the localized description when it is empty', () {
      final empty = EventTypeConfig.fromBuiltIn(EventType.health)
          .copyWith(description: '');
      expect(eventTypeDisplayDescription(en, empty),
          eventTypeDescription(en, EventType.health));
      expect(eventTypeDisplayDescription(en, empty), isNotEmpty);
    });
  });

  group('EventTypeLocalization', () {
    test('labelOf mirrors eventTypeName', () {
      for (final type in EventType.values) {
        expect(type.labelOf(en), eventTypeName(en, type));
        expect(type.labelOf(es), eventTypeName(es, type));
      }
    });
  });
}
