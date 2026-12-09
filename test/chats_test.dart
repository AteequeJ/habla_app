import 'package:flutter_test/flutter_test.dart';
import 'package:habla/features/chats/domain/contact.dart';
import 'package:habla/features/chats/presentation/chat_time.dart';

Map<String, dynamic> _row(String id, int order, {String? at, int unread = 0, String role = 'assistant'}) => {
      'id': id,
      'name': id,
      'region': 'es-ES',
      'avatar_emoji': '🙂',
      'relationship': 'friend',
      'contact_order': order,
      'sessions': at == null
          ? []
          : [
              {
                'last_message_preview': 'hola',
                'last_message_role': role,
                'last_message_at': at,
                'unread_count': unread,
              }
            ],
    };

void main() {
  test('Contact.fromJson reads the embedded chat thread', () {
    final c = Contact.fromJson(_row('lucia', 10, at: '2026-12-09T10:00:00Z', unread: 2, role: 'user'));
    expect(c.unread, 2);
    expect(c.lastMessage, 'hola');
    expect(c.lastMessageFromMe, isTrue);
    expect(c.lastMessageAt, isNotNull);

    final empty = Contact.fromJson(_row('ramon', 20));
    expect(empty.lastMessage, isNull);
    expect(empty.unread, 0);
  });

  test('contacts sort by most recent chat, then cast order', () {
    final list = [
      Contact.fromJson(_row('never-b', 30)),
      Contact.fromJson(_row('old', 10, at: '2026-12-01T10:00:00Z')),
      Contact.fromJson(_row('never-a', 20)),
      Contact.fromJson(_row('new', 40, at: '2026-12-09T10:00:00Z')),
    ]..sort(Contact.byRecency);
    expect(list.map((c) => c.id), ['new', 'old', 'never-a', 'never-b']);
  });

  group('chat times', () {
    final now = DateTime(2026, 12, 9, 18, 30); // a Wednesday

    test('list times', () {
      expect(chatListTime(DateTime(2026, 12, 9, 9, 5), now: now), '09:05');
      expect(chatListTime(DateTime(2026, 12, 8, 23, 0), now: now), 'ayer');
      expect(chatListTime(DateTime(2026, 12, 5, 12, 0), now: now), 'sábado');
      expect(chatListTime(DateTime(2026, 11, 20, 12, 0), now: now), '20/11/26');
    });

    test('day separators', () {
      expect(chatDayLabel(DateTime(2026, 12, 9, 1), now: now), 'Hoy');
      expect(chatDayLabel(DateTime(2026, 12, 8, 1), now: now), 'Ayer');
      expect(chatDayLabel(DateTime(2026, 12, 7, 1), now: now), 'Lunes');
      expect(chatDayLabel(DateTime(2026, 11, 2, 1), now: now), '2/11/2026');
    });
  });
}
