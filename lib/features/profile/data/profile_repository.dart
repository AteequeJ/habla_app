import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase.dart';
import '../domain/cefr.dart';
import '../domain/profile.dart';

class ProfileRepository {
  ProfileRepository(this._db);
  final SupabaseClient _db;

  Future<Profile?> fetch(String userId) async {
    final row = await _db
        .from('profiles')
        .select('user_id, display_name, cefr_level, level_updated_at, level_up_snoozed_at')
        .eq('user_id', userId)
        .maybeSingle();
    return row == null ? null : Profile.fromJson(row);
  }

  /// [suggested] when the learner accepted a level-up suggestion rather than picking a level.
  Future<void> setLevel(String userId, Cefr level, {bool suggested = false}) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await _db.from('profiles').update({
      'cefr_level': level.code,
      'level_source': suggested ? 'auto' : 'self',
      'level_updated_at': now,
      'updated_at': now,
    }).eq('user_id', userId);
  }

  /// "Not yet" to a level-up: it is offered again after more practice.
  Future<void> snoozeLevelUp(String userId) => _db.from('profiles').update({
        'level_up_snoozed_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('user_id', userId);
}

final profileRepositoryProvider =
    Provider((ref) => ProfileRepository(ref.watch(supabaseProvider)));

/// The signed-in user's id; changes only on sign-in / sign-out (not on token refresh).
final currentUserIdProvider = Provider<String?>((ref) {
  ref.watch(authStateProvider);
  return ref.watch(supabaseProvider).auth.currentUser?.id;
});

/// The signed-in user's profile, or null when signed out.
final profileProvider = FutureProvider<Profile?>((ref) async {
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) return null;
  return ref.watch(profileRepositoryProvider).fetch(userId);
});
