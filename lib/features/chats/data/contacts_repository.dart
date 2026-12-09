import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase.dart';
import '../../conversation/data/conversation_repository.dart';
import '../../profile/data/profile_repository.dart';
import '../domain/contact.dart';

class ContactsRepository {
  ContactsRepository(this._db);
  final SupabaseClient _db;

  /// All contacts, with the signed-in user's thread summary embedded (RLS returns only their own).
  Future<List<Contact>> fetchAll() async {
    final rows = await _db
        .from('characters')
        .select('id, name, region, avatar_emoji, relationship, contact_order, '
            'sessions(last_message_preview, last_message_role, last_message_at, unread_count)')
        .eq('is_contact', true)
        .eq('sessions.kind', 'chat');
    return rows.map(Contact.fromJson).toList()..sort(Contact.byRecency);
  }
}

final contactsRepositoryProvider =
    Provider((ref) => ContactsRepository(ref.watch(supabaseProvider)));

final contactsProvider = FutureProvider<List<Contact>>((ref) {
  ref.watch(currentUserIdProvider); // refetch on sign-in / sign-out
  return ref.watch(contactsRepositoryProvider).fetchAll();
});

/// Runs once per app launch (and per signed-in user): maybe a character texts first.
/// Failures are ignored — it's a nice-to-have, never a blocker.
final appOpenNudgeProvider = FutureProvider<String?>((ref) async {
  if (ref.watch(currentUserIdProvider) == null) return null;
  try {
    return await ref.read(conversationRepositoryProvider).nudge();
  } catch (_) {
    return null;
  }
});
