// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0

/// Kind of official announcement, used for the icon and the badge.
enum OfficialNotificationType { info, update, warning }

/// One official announcement published by the developer.
///
/// The feed is a public JSON file (a GitHub gist in practice) so the
/// developer can publish notices without shipping a new build. The inbox only
/// depends on this model: a server or a different feed can replace the gist
/// without touching the UI.
class OfficialNotification {
  final String id;
  final String title;
  final String body;
  final DateTime? publishedAt;
  final OfficialNotificationType type;

  /// Optional HTTPS link opened from the notice (store page, release notes,
  /// website...). HTTP and other schemes are rejected when parsing.
  final Uri? url;

  const OfficialNotification({
    required this.id,
    required this.title,
    required this.body,
    this.publishedAt,
    this.type = OfficialNotificationType.info,
    this.url,
  });

  bool isRead(Set<String> seenIds) => seenIds.contains(id);
}
