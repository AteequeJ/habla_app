import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase.dart';
import '../../practice/data/practice_repository.dart';
import '../../practice/domain/practice.dart';
import '../../profile/data/profile_repository.dart';
import '../../profile/domain/profile.dart';
import '../../scenarios/data/scenario_repository.dart';
import '../../scenarios/domain/scenario.dart';
import '../domain/level_up.dart';
import '../domain/progress.dart';

/// Reads what the converse function records about the learner (RLS: own rows only).
class ProgressRepository {
  ProgressRepository(this._db);
  final SupabaseClient _db;

  Future<Progress> fetch(List<Scenario> scenarios, Profile? profile, Practice practice) async {
    final levelUp = _levelUp(profile);
    final (rows, next) = await (Future.wait<List<Map<String, dynamic>>>([
      _db.from('error_profile').select('category, count'),
      _db.from('can_do_progress').select('scenario_id, best_result'),
    ]), levelUp).wait;
    return Progress.fromRows(
      practice: practice,
      errors: rows[0],
      canDo: rows[1],
      scenarios: scenarios,
      levelUp: next,
    );
  }

  Future<LevelUp?> _levelUp(Profile? profile) async {
    final level = profile?.level;
    if (level == null) return null;
    final since = (profile!.levelUpSince ?? DateTime.utc(2000)).toUtc().toIso8601String();
    final (sessions, messages) = await (
      _db
          .from('sessions')
          .select('scenario_id')
          .eq('kind', 'scenario')
          .eq('goal_achieved', true)
          .eq('cefr_level', level.code)
          .gte('started_at', since),
      _db
          .from('messages')
          .select('corrections:meta->corrections')
          .eq('role', 'user')
          .gte('created_at', since)
          .order('created_at', ascending: false)
          .limit(LevelUp.recentMessages),
    ).wait;
    return LevelUp.fromRows(level: level, sessions: sessions, messages: messages);
  }

  /// The latest corrections in [category], newest first.
  Future<List<Mistake>> recentMistakes(String category) async {
    final rows = await _db
        .from('error_events')
        .select('original, corrected, explanation')
        .eq('category', category)
        .order('created_at', ascending: false)
        .limit(20);
    return rows.map(Mistake.fromJson).toList();
  }
}

final progressRepositoryProvider =
    Provider((ref) => ProgressRepository(ref.watch(supabaseProvider)));

/// Null when signed out.
final progressProvider = FutureProvider<Progress?>((ref) async {
  if (ref.watch(currentUserIdProvider) == null) return null;
  final repository = ref.watch(progressRepositoryProvider);
  final scenarios = ref.watch(scenariosProvider.future);
  final profile = ref.watch(profileProvider.future);
  final practice = await ref.watch(practiceProvider.future);
  return practice == null ? null : repository.fetch(await scenarios, await profile, practice);
});

final recentMistakesProvider = FutureProvider.autoDispose.family<List<Mistake>, String>(
  (ref, category) => ref.watch(progressRepositoryProvider).recentMistakes(category),
);
