import 'package:fsrs/fsrs.dart' as fsrs;

enum CardSource { word, error }

/// A review card: a tapped word (Spanish → English) or a past mistake (what you wrote → the fix).
///
/// Scheduling state is stored in the `flashcards` row and run through FSRS on the device.
/// DB `state`: 0 new, 1 learning, 2 review, 3 relearning (FSRS has no "new": it's learning, step 0).
class Flashcard {
  const Flashcard({
    required this.id,
    required this.front,
    required this.back,
    required this.source,
    required this.due,
    this.note,
    this.context,
    this.category,
    this.state = 0,
    this.step,
    this.stability = 0,
    this.difficulty = 0,
    this.reps = 0,
    this.lapses = 0,
    this.lastReview,
  });

  final String id;
  final String front;
  final String back;
  final CardSource source;
  final String? note;
  final String? context;
  final String? category;

  final DateTime due;
  final int state;
  final int? step;
  final double stability;
  final double difficulty;
  final int reps;
  final int lapses;
  final DateTime? lastReview;

  bool get isNew => state == 0;

  static const columns = 'id, front, back, source, note, context_sentence, error_category, '
      'due, state, learning_step, stability, difficulty, reps, lapses, last_review';

  factory Flashcard.fromJson(Map<String, dynamic> j) => Flashcard(
        id: j['id'] as String,
        front: j['front'] as String,
        back: j['back'] as String,
        source: j['source'] == 'word' ? CardSource.word : CardSource.error,
        note: j['note'] as String?,
        context: j['context_sentence'] as String?,
        category: j['error_category'] as String?,
        due: DateTime.parse(j['due'] as String).toUtc(),
        state: (j['state'] as num?)?.toInt() ?? 0,
        step: (j['learning_step'] as num?)?.toInt(),
        stability: (j['stability'] as num?)?.toDouble() ?? 0,
        difficulty: (j['difficulty'] as num?)?.toDouble() ?? 0,
        reps: (j['reps'] as num?)?.toInt() ?? 0,
        lapses: (j['lapses'] as num?)?.toInt() ?? 0,
        lastReview: DateTime.tryParse(j['last_review'] as String? ?? '')?.toUtc(),
      );

  /// This card as FSRS sees it.
  fsrs.Card toFsrs() => isNew
      ? fsrs.Card(cardId: 0, due: due)
      : fsrs.Card(
          cardId: 0,
          state: fsrs.State.fromValue(state),
          step: step,
          stability: stability,
          difficulty: difficulty,
          due: due,
          lastReview: lastReview,
        );

  /// Columns to write after reviewing this card with [rating] at [now] (UTC).
  Map<String, dynamic> reviewUpdate(fsrs.Scheduler scheduler, fsrs.Rating rating, DateTime now) {
    final next = scheduler.reviewCard(toFsrs(), rating, reviewDateTime: now).card;
    final lapsed = rating == fsrs.Rating.again && state == fsrs.State.review.value;
    return {
      'state': next.state.value,
      'learning_step': next.step,
      'stability': next.stability,
      'difficulty': next.difficulty,
      'due': next.due.toIso8601String(),
      'last_review': now.toIso8601String(),
      'reps': reps + 1,
      'lapses': lapses + (lapsed ? 1 : 0),
      'elapsed_days': lastReview == null ? 0 : now.difference(lastReview!).inDays,
      'scheduled_days': next.due.difference(now).inDays,
    };
  }

  /// When the card would next be due for each rating, e.g. {again: 1 min, good: 10 min}.
  Map<fsrs.Rating, Duration> previewIntervals(fsrs.Scheduler scheduler, DateTime now) => {
        for (final r in fsrs.Rating.values)
          r: scheduler.reviewCard(toFsrs(), r, reviewDateTime: now).card.due.difference(now),
      };
}

/// "1 min", "10 min", "3 h", "4 d", "2 mo", "1 y".
String intervalLabel(Duration d) {
  if (d.inMinutes < 60) return '${d.inMinutes < 1 ? 1 : d.inMinutes} min';
  if (d.inHours < 24) return '${d.inHours} h';
  if (d.inDays < 30) return '${d.inDays} d';
  if (d.inDays < 365) return '${(d.inDays / 30).round()} mo';
  return '${(d.inDays / 365).toStringAsFixed(d.inDays < 730 ? 1 : 0)} y';
}
