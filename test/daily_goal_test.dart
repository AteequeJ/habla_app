import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habla/features/practice/data/practice_repository.dart';
import 'package:habla/features/practice/domain/practice.dart';
import 'package:habla/features/practice/presentation/daily_goal.dart';
import 'package:habla/features/profile/data/profile_repository.dart';

class _FakeRepository implements PracticeRepository {
  _FakeRepository(this.days, this.goal);
  final Map<DateTime, int> days;
  int goal;
  bool fail = false;

  @override
  Future<Practice> fetch(String userId) async => Practice(goal: goal, days: days);

  @override
  Future<void> setGoal(String userId, int goal) async {
    if (fail) throw Exception('offline');
    this.goal = goal;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final now = DateTime(2027, 1, 2, 9);
  Practice of(Map<DateTime, int> days, {int goal = 10}) => Practice(goal: goal, days: days);

  test('streak counts back over month ends, and today is not lost yet', () {
    final days = {DateTime(2027, 1, 1): 1, DateTime(2026, 12, 31): 2, DateTime(2026, 12, 30): 12, DateTime(2026, 12, 28): 9};
    expect(of(days).streak(now), 3, reason: 'nothing today yet, gap on the 29th');
    expect(of({...days, now: 1}).streak(now), 4);
    expect(of(days).streak(DateTime(2027, 1, 3)), 0, reason: 'the 2nd was missed');
    expect(of({}).streak(now), 0);
  });

  test('goal is met at the goal, and does not affect the streak', () {
    expect(of({now: 9}).goalMetOn(now), isFalse);
    expect(of({now: 10}).goalMetOn(now), isTrue);
    expect(of({now: 1}, goal: 30).streak(now), 1);
  });

  test('reads rows, ignoring empty days', () {
    final p = Practice.fromRows(goal: 5, rows: [
      {'day': '2027-01-02', 'messages': 4},
      {'day': '2027-01-01', 'messages': 0},
    ]);
    expect((p.messagesOn(now), p.totalMessages, p.daysPractised), (4, 4, 1));
  });

  testWidgets('shows today, and changing the goal updates it', (tester) async {
    final today = DateTime.now();
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    final repository = _FakeRepository({today: 6, yesterday: 3}, 10);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUserIdProvider.overrideWithValue('u'),
          practiceRepositoryProvider.overrideWithValue(repository),
        ],
        child: const MaterialApp(home: Scaffold(body: DailyGoalPill())),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('2 · 6/10'));
    await tester.pumpAndSettle();
    expect(find.text('6 of 10 messages today, 4 to go.'), findsOneWidget);

    repository.fail = true;
    await tester.tap(find.text('5 a day'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not save'), findsOneWidget);

    repository.fail = false;
    await tester.tap(find.text('5 a day'));
    await tester.pumpAndSettle();
    expect(find.text('Goal reached: 6 messages today.'), findsOneWidget);
    expect(find.text('2 · ¡Hecho!'), findsOneWidget);
  });
}
