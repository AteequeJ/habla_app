import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habla/features/practice/data/practice_repository.dart';
import 'package:habla/features/practice/domain/practice.dart';
import 'package:habla/features/profile/data/profile_repository.dart';
import 'package:habla/features/progress/data/progress_repository.dart';
import 'package:habla/features/progress/domain/progress.dart';
import 'package:habla/features/progress/presentation/progress_screen.dart';
import 'package:habla/features/review/data/flashcards_repository.dart';
import 'package:habla/features/scenarios/domain/scenario.dart';

Scenario scene(String id) => Scenario(
      id: id,
      title: 'Scene $id',
      titleEs: 'Escena $id',
      emoji: '☕',
      goal: 'Goal',
      cefrMin: 'A1',
      cefrMax: 'A2',
      characterId: 'lucia',
      characterName: 'Lucía',
      region: 'es-ES',
    );

Progress sample() => Progress.fromRows(
      practice: Practice(
        goal: 10,
        days: {DateTime(2026, 12, 1): 3, DateTime(2026, 12, 2): 0, DateTime(2026, 12, 5): 4},
      ),
      errors: [
        {'category': 'articles', 'count': 2},
        {'category': 'ser_estar', 'count': 5},
      ],
      canDo: [
        {'scenario_id': 'a', 'best_result': 'achieved'},
        {'scenario_id': 'b', 'best_result': 'attempted'},
      ],
      scenarios: [scene('a'), scene('b'), scene('c')],
    );

Future<void> pump(WidgetTester tester, Progress progress) async {
  tester.view.physicalSize = const Size(390, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        profileProvider.overrideWith((ref) async => null),
        practiceProvider.overrideWith((ref) async => null),
        cardCountsProvider.overrideWith((ref) async => (due: 0, total: 0)),
        progressProvider.overrideWith((ref) async => progress),
        recentMistakesProvider.overrideWith(
          (ref, category) async => const [
            Mistake(original: 'soy cansado', corrected: 'estoy cansado', explanation: 'A state.'),
          ],
        ),
      ],
      child: const MaterialApp(home: ProgressScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('combines rows into totals, sorted weak spots and scene statuses', () {
    final p = sample();
    expect(p.messages, 7);
    expect(p.daysPractised, 2, reason: 'days without messages do not count');
    expect(p.weakSpots.map((w) => w.label), ['Ser vs estar', 'Articles']);
    expect(p.scenes.map((s) => s.status),
        [SceneStatus.achieved, SceneStatus.started, SceneStatus.notTried]);
    expect(p.scenesAchieved, 1);
  });

  test('unknown categories fall back to Other', () {
    expect(const WeakSpot(category: 'new_one', count: 1).label, 'Other');
  });

  testWidgets('shows progress, and examples when a weak spot is tapped', (tester) async {
    await pump(tester, sample());
    expect(find.text('1 of 3 scenes completed'), findsOneWidget);
    expect(find.text('A1–A2 · Completed'), findsOneWidget);

    await tester.tap(find.text('Ser vs estar'));
    await tester.pumpAndSettle();
    expect(find.text('estoy cansado'), findsOneWidget);
    expect(find.text('A state.'), findsOneWidget);
  });

  testWidgets('a new learner sees the empty state', (tester) async {
    await pump(
      tester,
      Progress.fromRows(practice: Practice(goal: 10, days: {}), errors: [], canDo: [], scenarios: [scene('a')]),
    );
    expect(find.textContaining('No corrections yet'), findsOneWidget);
  });
}
