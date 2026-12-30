import 'dart:ui';

import '../../../core/theme.dart';

/// A chat contact: an AI character, plus a summary of the learner's thread with them.
class Contact {
  const Contact({
    required this.id,
    required this.name,
    required this.region,
    required this.avatarEmoji,
    required this.order,
    this.relationship,
    this.lastMessage,
    this.lastMessageFromMe = false,
    this.lastMessageAt,
    this.unread = 0,
  });

  final String id;
  final String name;
  final String region;
  final String avatarEmoji;
  final int order;
  final String? relationship;
  final String? lastMessage;
  final bool lastMessageFromMe;
  final DateTime? lastMessageAt;
  final int unread;

  /// Contacts rotate through the pastels in cast order, so neighbours never share a colour.
  Color get color => AppColors.pastelAt(order);

  String get regionFlag => region == 'es-MX' ? '🇲🇽' : '🇪🇸';

  factory Contact.fromJson(Map<String, dynamic> j) {
    final sessions = j['sessions'] as List? ?? const [];
    final chat = sessions.isEmpty ? null : (sessions.first as Map).cast<String, dynamic>();
    return Contact(
      id: j['id'] as String,
      name: j['name'] as String,
      region: j['region'] as String,
      avatarEmoji: j['avatar_emoji'] as String? ?? '🙂',
      order: j['contact_order'] as int? ?? 0,
      relationship: j['relationship'] as String?,
      lastMessage: chat?['last_message_preview'] as String?,
      lastMessageFromMe: chat?['last_message_role'] == 'user',
      lastMessageAt: DateTime.tryParse(chat?['last_message_at'] as String? ?? '')?.toLocal(),
      unread: chat?['unread_count'] as int? ?? 0,
    );
  }

  /// Most recent chats first (like a messaging app); contacts never chatted with after, in cast order.
  static int byRecency(Contact a, Contact b) {
    final at = a.lastMessageAt, bt = b.lastMessageAt;
    if (at != null && bt != null) return bt.compareTo(at);
    if (at != null) return -1;
    if (bt != null) return 1;
    return a.order.compareTo(b.order);
  }
}
