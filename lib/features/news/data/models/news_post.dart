import 'package:flutter/painting.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/utils/json_utils.dart';

/// Badge colours: a preset name understood by the website, or a `#RGB` / `#RRGGBB` value.
abstract final class NewsBadgeColor {
  static const primary = 'primary';
  static const success = 'success';
  static const warning = 'warning';
  static const danger = 'danger';
  static const info = 'info';
  static const neutral = 'neutral';
  static const presets = [primary, success, warning, danger, info, neutral];

  static final _hex = RegExp(r'^#(?:[0-9a-fA-F]{3}|[0-9a-fA-F]{6})$');

  static bool isHex(String? value) => value != null && _hex.hasMatch(value);

  static bool isValid(String? value) =>
      value != null && (presets.contains(value) || isHex(value));

  /// Colour shown in the CRM for [value]; null when there is no badge colour.
  static Color? resolve(String? value) {
    switch (value) {
      case null:
      case '':
        return null;
      case primary:
        return BrandColors.primary;
      case success:
        return BrandColors.success;
      case warning:
        return BrandColors.warning;
      case danger:
        return BrandColors.danger;
      case info:
        return BrandColors.info;
      case neutral:
        return const Color(0xFF64748B);
    }
    if (!isHex(value)) return null;
    var hex = value.substring(1);
    if (hex.length == 3) hex = hex.split('').map((c) => '$c$c').join();
    final argb = int.tryParse('FF$hex', radix: 16);
    return argb == null ? null : Color(argb);
  }
}

/// A news item / announcement shown on the public website.
class NewsPost {
  const NewsPost({
    required this.id,
    required this.title,
    required this.slug,
    required this.content,
    this.badgeText,
    this.badgeColor,
    this.imageUrl,
    this.actionUrl,
    this.actionButtonText,
    this.eventTime,
    this.isPinned = false,
    this.isPublished = true,
    this.isLive = false,
    this.publishedAt,
    this.createdBy,
    this.createdAt,
  });

  final int id;
  final String title;
  final String slug;

  /// Markdown.
  final String content;
  final String? badgeText;
  final String? badgeColor;
  final String? imageUrl;
  final String? actionUrl;
  final String? actionButtonText;

  /// Free text, e.g. "Today from 16:00 to 17:00".
  final String? eventTime;
  final bool isPinned;
  final bool isPublished;

  /// Published and not scheduled for later: what the website actually shows.
  final bool isLive;
  final DateTime? publishedAt;
  final String? createdBy;
  final DateTime? createdAt;

  bool get hasBadge => (badgeText ?? '').isNotEmpty;
  bool get hasImage => (imageUrl ?? '').isNotEmpty;
  bool get hasAction => (actionUrl ?? '').isNotEmpty;

  factory NewsPost.fromJson(JsonMap json) => NewsPost(
    id: asInt(json['id']),
    title: asString(json['title']),
    slug: asString(json['slug']),
    content: asString(json['content']),
    badgeText: asStringOrNull(json['badge_text']),
    badgeColor: asStringOrNull(json['badge_color']),
    imageUrl: asStringOrNull(json['image_url']),
    actionUrl: asStringOrNull(json['action_url']),
    actionButtonText: asStringOrNull(json['action_button_text']),
    eventTime: asStringOrNull(json['event_time']),
    isPinned: asBool(json['is_pinned']),
    isPublished: asBool(json['is_published']),
    isLive: asBool(json['is_live']),
    publishedAt: asDateTimeOrNull(json['published_at']),
    createdBy: asStringOrNull(json['created_by']),
    createdAt: asDateTimeOrNull(json['created_at']),
  );
}

/// Body of `POST /news` and `PATCH /news/{id}`.
class NewsPayload {
  const NewsPayload({
    required this.title,
    required this.content,
    this.badgeText,
    this.badgeColor,
    this.actionUrl,
    this.actionButtonText,
    this.eventTime,
    this.isPinned = false,
    this.isPublished = true,
  });

  final String title;
  final String content;
  final String? badgeText;
  final String? badgeColor;
  final String? actionUrl;
  final String? actionButtonText;
  final String? eventTime;
  final bool isPinned;
  final bool isPublished;

  static String? _clean(String? value) {
    final t = value?.trim();
    return (t == null || t.isEmpty) ? null : t;
  }

  /// JSON body: empty optional fields are sent as null so an edit can clear them.
  JsonMap toJson() => {
    'title': title.trim(),
    'content': content.trim(),
    'badge_text': _clean(badgeText),
    'badge_color': _clean(badgeText) == null ? null : _clean(badgeColor),
    'action_url': _clean(actionUrl),
    'action_button_text': _clean(actionUrl) == null ? null : _clean(actionButtonText),
    'event_time': _clean(eventTime),
    'is_pinned': isPinned,
    'is_published': isPublished,
  };

  /// Flat text fields of the multipart form (create with an image); empty values are omitted.
  List<MapEntry<String, String>> toFormFields() => [
    MapEntry('title', title.trim()),
    MapEntry('content', content.trim()),
    if (_clean(badgeText) != null) MapEntry('badge_text', _clean(badgeText)!),
    if (_clean(badgeText) != null && _clean(badgeColor) != null)
      MapEntry('badge_color', _clean(badgeColor)!),
    if (_clean(actionUrl) != null) MapEntry('action_url', _clean(actionUrl)!),
    if (_clean(actionUrl) != null && _clean(actionButtonText) != null)
      MapEntry('action_button_text', _clean(actionButtonText)!),
    if (_clean(eventTime) != null) MapEntry('event_time', _clean(eventTime)!),
    MapEntry('is_pinned', isPinned ? '1' : '0'),
    MapEntry('is_published', isPublished ? '1' : '0'),
  ];
}
