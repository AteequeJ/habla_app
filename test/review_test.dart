import 'package:flutter_test/flutter_test.dart';
import 'package:fsrs/fsrs.dart' as fsrs;
import 'package:habla/features/review/domain/flashcard.dart';

Map<String, dynamic> row({Map<String, dynamic> extra = const {}}) => {
      'id': 'c1',
      'front': 'mercado',
      'back': 'market',
      'source': 'word',
      'note': 'A place where food is sold.',
      'context_sentence': 'Voy al mercado.',
      'error_category': null,
      'due': '2026-12-10T09:00:00Z',
      'state': 0,
      'learning_step': null,
      'stability': 0,
      'difficulty': 0,
      'reps': 0,
      'lapses': 0,
      'last_review': null,
      ...extra,
    };

void main() {
  final scheduler = fsrs.Scheduler(enableFuzzing: false);
  final now = DateTime.utc(2026, 12, 10, 10);

  test('parses a new word card', () {
    final c = Flashcard.fromJson(row());
    expect(c.source, CardSource.word);
    expect(c.isNew, isTrue);
    expect(c.toFsrs().state, fsrs.State.learning);
    expect(c.toFsrs().step, 0);
  });

  test('error cards parse as error source', () {
    final c = Flashcard.fromJson(row(extra: {'source': 'error', 'front': 'Yo tiene', 'back': 'Yo tengo'}));
    expect(c.source, CardSource.error);
  });

  test('reviewing a new card moves it out of "new" and schedules it later', () {
    final u = Flashcard.fromJson(row()).reviewUpdate(scheduler, fsrs.Rating.good, now);
    expect(u['state'], isNot(0));
    expect(u['reps'], 1);
    expect(u['lapses'], 0);
    expect(DateTime.parse(u['due'] as String).isAfter(now), isTrue);
  });

  test('easy pushes a card further out than again', () {
    final i = Flashcard.fromJson(row()).previewIntervals(scheduler, now);
    expect(i[fsrs.Rating.again]! < i[fsrs.Rating.good]!, isTrue);
    expect(i[fsrs.Rating.good]! <= i[fsrs.Rating.easy]!, isTrue);
  });

  test('forgetting a review card counts a lapse and survives a round trip', () {
    // Learn it, then come back 10 days later and forget it.
    var c = Flashcard.fromJson(row());
    for (final t in [now, now.add(const Duration(minutes: 10))]) {
      c = Flashcard.fromJson(row(extra: {...c.reviewUpdate(scheduler, fsrs.Rating.good, t), 'last_review': t.toIso8601String()}));
    }
    expect(c.state, fsrs.State.review.value);
    final later = now.add(const Duration(days: 10));
    final u = c.reviewUpdate(scheduler, fsrs.Rating.again, later);
    expect(u['lapses'], 1);
    expect(u['state'], fsrs.State.relearning.value);
  });

  test('interval labels', () {
    expect(intervalLabel(const Duration(seconds: 20)), '1 min');
    expect(intervalLabel(const Duration(minutes: 10)), '10 min');
    expect(intervalLabel(const Duration(hours: 5)), '5 h');
    expect(intervalLabel(const Duration(days: 4)), '4 d');
    expect(intervalLabel(const Duration(days: 60)), '2 mo');
  });
}
