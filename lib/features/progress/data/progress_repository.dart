import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase.dart';
import '../../profile/data/profile_repository.dart';
import '../../scenarios/data/scenario_repository.dart';
import '../../scenarios/domain/scenario.dart';
import '../domain/progress.dart';

/// Reads what the converse function records about the learner (RLS: own rows only).
class ProgressRepository {
  ProgressRepository(this._db);
  final SupabaseClient _db;

  Future<Progress> fetch(List<Scenario> scenarios) async {
    final rows = await Future.wait<List<Map<String, dynamic>>>([
      _db.from('usage').select('chat_turns'),
      _db.from('error_profile').select('category, count'),
      _db.from('can_do_progress').select('scenario_id, best_result'),
    ]);
    return Progress.fromRows(
      usage: rows[0],
      errors: rows[1],
      canDo: rows[2],
      scenarios: scenarios,
    );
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
  return repository.fetch(await ref.watch(scenariosProvider.future));
});

final recentMistakesProvider = FutureProvider.autoDispose.family<List<Mistake>, String>(
  (ref, category) => ref.watch(progressRepositoryProvider).recentMistakes(category),
);
