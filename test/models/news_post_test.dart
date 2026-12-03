import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:softel_crm/features/news/data/models/news_post.dart';

void main() {
  test('parses a post with every optional part', () {
    final post = NewsPost.fromJson({
      'id': 7,
      'title': 'Maintenance',
      'slug': 'maintenance',
      'content': 'The **server** is offline.',
      'badge_text': 'تنبيه هام',
      'badge_color': 'warning',
      'image_url': 'https://crm.test/storage/news/images/a.jpg',
      'action_url': 'https://forms.gle/abc',
      'action_button_text': 'املأ الاستبيان',
      'event_time': 'اليوم من 16:00 إلى 17:00',
      'is_pinned': true,
      'is_published': true,
      'is_live': true,
      'published_at': '2026-11-24T10:00:00+01:00',
      'created_by': 'Samir',
    });

    expect(post.id, 7);
    expect(post.hasBadge, isTrue);
    expect(post.hasImage, isTrue);
    expect(post.hasAction, isTrue);
    expect(post.isPinned, isTrue);
    expect(post.isLive, isTrue);
    expect(post.eventTime, 'اليوم من 16:00 إلى 17:00');
    expect(post.publishedAt, isNotNull);
  });

  test('a plain post has no badge, image or action', () {
    final post = NewsPost.fromJson({
      'id': 1,
      'title': 'Hello',
      'slug': 'hello',
      'content': 'Body',
      'badge_text': null,
      'image_url': null,
      'action_url': '',
    });

    expect(post.hasBadge, isFalse);
    expect(post.hasImage, isFalse);
    expect(post.hasAction, isFalse);
    expect(post.isPinned, isFalse);
  });

  test('the JSON payload clears empty optional fields with null', () {
    final json = const NewsPayload(
      title: '  Title ',
      content: ' Body ',
      badgeText: '  ',
      badgeColor: 'warning',
      actionUrl: '',
      actionButtonText: 'Open',
      eventTime: '',
      isPinned: true,
    ).toJson();

    expect(json['title'], 'Title');
    expect(json['content'], 'Body');
    expect(json['badge_text'], isNull);
    expect(json['badge_color'], isNull, reason: 'no colour without a badge');
    expect(json['action_url'], isNull);
    expect(json['action_button_text'], isNull, reason: 'no label without a link');
    expect(json['event_time'], isNull);
    expect(json['is_pinned'], isTrue);
    expect(json['is_published'], isTrue);
  });

  test('the multipart fields omit empty values and encode booleans as 1/0', () {
    final fields = {
      for (final f in const NewsPayload(
        title: 'T',
        content: 'C',
        badgeText: 'Survey',
        badgeColor: '#D97706',
        actionUrl: 'https://forms.gle/abc',
        actionButtonText: 'Fill in',
        isPublished: false,
      ).toFormFields())
        f.key: f.value,
    };

    expect(fields['badge_text'], 'Survey');
    expect(fields['badge_color'], '#D97706');
    expect(fields['action_url'], 'https://forms.gle/abc');
    expect(fields.containsKey('event_time'), isFalse);
    expect(fields['is_pinned'], '0');
    expect(fields['is_published'], '0');
  });

  test('badge colours: presets, hex (3 and 6 digits) and invalid values', () {
    expect(NewsBadgeColor.resolve(null), isNull);
    expect(NewsBadgeColor.resolve('warning'), isNotNull);
    expect(NewsBadgeColor.resolve('#D97706'), const Color(0xFFD97706));
    expect(NewsBadgeColor.resolve('#f00'), const Color(0xFFFF0000));
    expect(NewsBadgeColor.resolve('purple'), isNull);
    expect(NewsBadgeColor.isValid('success'), isTrue);
    expect(NewsBadgeColor.isValid('#12345'), isFalse);
  });
}
