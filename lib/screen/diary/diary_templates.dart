// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';

class DiaryTemplate {
  final String id;
  final String nameKey;
  final String hintKey;
  final IconData icon;
  final String? Function(AppLocalizations l10n) content;

  const DiaryTemplate({
    required this.id,
    required this.nameKey,
    required this.hintKey,
    required this.icon,
    required this.content,
  });

  String getTitle(Map<String, String> l10n) => l10n[nameKey] ?? nameKey;
  String getHint(Map<String, String> l10n) => l10n[hintKey] ?? hintKey;
}

final diaryTemplates = [
  DiaryTemplate(
    id: 'free',
    nameKey: 'diaryTemplateFree',
    hintKey: 'diaryTemplateFreeHint',
    icon: Icons.edit_note_rounded,
    content: (l10n) => null,
  ),
  DiaryTemplate(
    id: 'gratitude',
    nameKey: 'diaryTemplateGratitude',
    hintKey: 'diaryTemplateGratitudeHint',
    icon: Icons.favorite_rounded,
    content: (l10n) => l10n.diaryTemplateGratitudeBody,
  ),
  DiaryTemplate(
    id: 'reflection',
    nameKey: 'diaryTemplateReflection',
    hintKey: 'diaryTemplateReflectionHint',
    icon: Icons.self_improvement_rounded,
    content: (l10n) => l10n.diaryTemplateReflectionBody,
  ),
  DiaryTemplate(
    id: 'dream',
    nameKey: 'diaryTemplateDream',
    hintKey: 'diaryTemplateDreamHint',
    icon: Icons.nights_stay_rounded,
    content: (l10n) => l10n.diaryTemplateDreamBody,
  ),
  DiaryTemplate(
    id: 'meeting',
    nameKey: 'diaryTemplateMeeting',
    hintKey: 'diaryTemplateMeetingHint',
    icon: Icons.groups_rounded,
    content: (l10n) => l10n.diaryTemplateMeetingBody,
  ),
  DiaryTemplate(
    id: 'mood',
    nameKey: 'diaryTemplateMood',
    hintKey: 'diaryTemplateMoodHint',
    icon: Icons.mood_rounded,
    content: (l10n) => l10n.diaryTemplateMoodBody,
  ),
  DiaryTemplate(
    id: 'idea',
    nameKey: 'diaryTemplateIdea',
    hintKey: 'diaryTemplateIdeaHint',
    icon: Icons.lightbulb_rounded,
    content: (l10n) => l10n.diaryTemplateIdeaBody,
  ),
  DiaryTemplate(
    id: 'week_review',
    nameKey: 'diaryTemplateWeek',
    hintKey: 'diaryTemplateWeekHint',
    icon: Icons.calendar_view_week_rounded,
    content: (l10n) => l10n.diaryTemplateWeekBody,
  ),
];
