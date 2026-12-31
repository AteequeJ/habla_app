import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase.dart';
import '../../profile/data/profile_repository.dart';
import '../domain/practice.dart';

class PracticeRepository {
  PracticeRepository(this._db);
  final SupabaseClient _db;

  Future<Practice> fetch(String userId) async {
    final (profile, rows) = await (
      _db.from('profiles').select('daily_goal').eq('user_id', userId).single(),
      _db.rpc<List<dynamic>>(
        'practice_days',
        params: {'p_offset_minutes': DateTime.now().timeZoneOffset.inMinutes},
      ),
    ).wait;
    return Practice.fromRows(
      goal: profile['daily_goal'] as int,
      rows: rows.cast<Map<String, dynamic>>(),
    );
  }

  Future<void> setGoal(String userId, int goal) =>
      _db.from('profiles').update({'daily_goal': goal}).eq('user_id', userId);
}

final practiceRepositoryProvider =
    Provider((ref) => PracticeRepository(ref.watch(supabaseProvider)));

/// Null when signed out. Chats and scenes invalidate it after each message the learner sends.
final practiceProvider = FutureProvider<Practice?>((ref) async {
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) return null;
  return ref.watch(practiceRepositoryProvider).fetch(userId);
});
