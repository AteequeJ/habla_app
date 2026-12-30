import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fsrs/fsrs.dart' as fsrs;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase.dart';
import '../../profile/data/profile_repository.dart';
import '../domain/flashcard.dart';

/// Cards per review session, so a backlog never turns into a 200-card slog.
const sessionSize = 20;

class FlashcardsRepository {
  FlashcardsRepository(this._db);
  final SupabaseClient _db;
  final scheduler = fsrs.Scheduler();

  String get _now => DateTime.now().toUtc().toIso8601String();

  /// Cards due now, oldest due first (RLS: the user's own).
  Future<List<Flashcard>> due({int limit = sessionSize}) async {
    final rows = await _db
        .from('flashcards')
        .select(Flashcard.columns)
        .lte('due', _now)
        .order('due', ascending: true)
        .limit(limit);
    return rows.map(Flashcard.fromJson).toList();
  }

  Future<({int due, int total})> counts() async {
    final results = await Future.wait([
      _db.from('flashcards').select('id').lte('due', _now).count(CountOption.exact),
      _db.from('flashcards').select('id').count(CountOption.exact),
    ]);
    return (due: results[0].count, total: results[1].count);
  }

  /// Schedules [card] with FSRS for [rating], saves its new state and returns the saved card.
  Future<Flashcard> review(Flashcard card, fsrs.Rating rating) async {
    final update = card.reviewUpdate(scheduler, rating, DateTime.now().toUtc());
    final row = await _db
        .from('flashcards')
        .update(update)
        .eq('id', card.id)
        .select(Flashcard.columns)
        .single();
    return Flashcard.fromJson(row);
  }

  Future<void> delete(String id) => _db.from('flashcards').delete().eq('id', id);
}

final flashcardsRepositoryProvider =
    Provider((ref) => FlashcardsRepository(ref.watch(supabaseProvider)));

/// Due / total card counts, for the Repasar tab badge and screen.
final cardCountsProvider = FutureProvider<({int due, int total})>((ref) {
  if (ref.watch(currentUserIdProvider) == null) return (due: 0, total: 0);
  return ref.watch(flashcardsRepositoryProvider).counts();
});
