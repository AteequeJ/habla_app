import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase.dart';
import '../../profile/data/profile_repository.dart';
import '../domain/scenario.dart';

class ScenarioRepository {
  ScenarioRepository(this._db);
  final SupabaseClient _db;

  Future<List<Scenario>> fetchAll() async {
    final rows = await _db
        .from('scenarios')
        .select(
          'id, title, title_es, emoji, goal, cefr_min, cefr_max, character_id, owner_id, '
          'characters(name, region)',
        )
        .order('sort_order', ascending: true)
        .order('created_at'); // the learner's own scenes share a sort_order: newest first
    return rows.map(Scenario.fromJson).toList();
  }
}

final scenarioRepositoryProvider = Provider(
  (ref) => ScenarioRepository(ref.watch(supabaseProvider)),
);

/// Starter scenes plus the signed-in learner's own.
final scenariosProvider = FutureProvider<List<Scenario>>((ref) {
  ref.watch(currentUserIdProvider); // own scenes must not outlive a sign-out
  return ref.watch(scenarioRepositoryProvider).fetchAll();
});
