import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:habla/features/conversation/data/conversation_repository.dart';
import 'package:habla/features/practice/data/practice_repository.dart';
import 'package:habla/features/practice/domain/practice.dart';
import 'package:habla/features/profile/data/profile_repository.dart';
import 'package:habla/features/progress/data/progress_repository.dart';
import 'package:habla/features/progress/domain/progress.dart';
import 'package:habla/features/progress/presentation/progress_screen.dart';
import 'package:habla/features/review/data/flashcards_repository.dart';
import 'package:habla/features/scenarios/data/scenario_repository.dart';
import 'package:habla/features/scenarios/domain/scenario.dart';

const _scene = Scenario(
  id: 'own-1',
  title: 'Find a lost friend',
  titleEs: 'Buscar a un amigo',
  emoji: '📍',
  goal: 'Goal',
  cefrMin: 'A1',
  cefrMax: 'A1',
  characterId: 'lucia',
  characterName: 'Lucía',
  region: 'es-ES',
  isOwn: true,
);

class _FakeConversation implements ConversationRepository {
  final focuses = <String?>[];
  bool fail = false;

  @override
  Future<Scenario> createScene(String idea, {String? focus}) async {
    focuses.add(focus);
    if (fail) throw const ConversationException('The tutor is busy right now.');
    return _scene;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('a weak spot opens a scene about it, after a retry; Other has no button', (tester) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final conversation = _FakeConversation()..fail = true;
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, _) => const ProgressScreen()),
      GoRoute(path: '/scenario', builder: (_, s) => Text('playing ${(s.extra! as Scenario).id}')),
    ]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          conversationRepositoryProvider.overrideWithValue(conversation),
          profileProvider.overrideWith((ref) async => null),
          scenariosProvider.overrideWith((ref) async => []),
          practiceProvider.overrideWith((ref) async => null),
          cardCountsProvider.overrideWith((ref) async => (due: 0, total: 0)),
          recentMistakesProvider.overrideWith((ref, category) async => const <Mistake>[]),
          progressProvider.overrideWith(
            (ref) async => Progress.fromRows(
              practice: Practice(goal: 10, days: {}),
              errors: [
                {'category': 'ser_estar', 'count': 5},
                {'category': 'other', 'count': 1},
              ],
              canDo: [],
              scenarios: [],
            ),
          ),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Other'));
    await tester.pumpAndSettle();
    expect(find.text('Practise this'), findsNothing);
    await tester.tapAt(const Offset(200, 20)); // close the sheet
    await tester.pumpAndSettle();

    await tester.tap(find.text('Ser vs estar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Practise this'));
    await tester.pumpAndSettle();
    expect(find.text('The tutor is busy right now.'), findsOneWidget);

    conversation.fail = false;
    await tester.tap(find.text('Practise this'));
    await tester.pumpAndSettle();
    expect(conversation.focuses, ['ser_estar', 'ser_estar']);
    expect(find.text('playing own-1'), findsOneWidget);
  });
}
