import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habla/features/conversation/data/conversation_repository.dart';
import 'package:habla/features/scenarios/data/scenario_repository.dart';
import 'package:habla/features/scenarios/domain/scenario.dart';
import 'package:habla/features/scenarios/presentation/new_scene_sheet.dart';

final _json = {
  'id': 'own-1',
  'title': 'Return a broken phone',
  'title_es': 'Devolver un móvil',
  'emoji': '📱',
  'goal': 'Explain the problem and get a refund.',
  'cefr_min': 'B1',
  'cefr_max': 'B1',
  'character_id': 'javier',
  'owner_id': 'user-1',
  'characters': {'name': 'Javier', 'region': 'es-ES'},
};

class _FakeRepository implements ConversationRepository {
  final ideas = <String>[];
  String? failure;

  @override
  Future<Scenario> createScene(String idea, {String? focus}) async {
    ideas.add(idea);
    if (failure != null) throw ConversationException(failure!);
    return Scenario.fromJson(_json);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _FakeRepository repository;
  Scenario? result;

  Future<void> open(WidgetTester tester) async {
    repository = _FakeRepository();
    result = null;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          conversationRepositoryProvider.overrideWithValue(repository),
          scenariosProvider.overrideWith((ref) async => []),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => result = await showNewSceneSheet(context),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  test('scenes with an owner are the learner\'s own', () {
    expect(Scenario.fromJson(_json).isOwn, isTrue);
    expect(Scenario.fromJson({..._json, 'owner_id': null}).isOwn, isFalse);
  });

  testWidgets('creates a scene from an idea and returns it', (tester) async {
    await open(tester);
    await tester.tap(find.text('Create scene'));
    await tester.pumpAndSettle();
    expect(repository.ideas, isEmpty, reason: 'disabled until something is typed');

    await tester.enterText(find.byType(TextField), '  a broken phone ');
    await tester.pump();
    await tester.tap(find.text('Create scene'));
    await tester.pumpAndSettle();
    expect(repository.ideas, ['a broken phone']);
    expect(result?.id, 'own-1');
  });

  testWidgets('surprise me sends no idea; a failure is shown and can be retried', (tester) async {
    await open(tester);
    repository.failure = 'The tutor is busy right now.';
    await tester.tap(find.textContaining('Surprise me'));
    await tester.pumpAndSettle();
    expect(find.text('The tutor is busy right now.'), findsOneWidget);

    repository.failure = null;
    await tester.tap(find.textContaining('Surprise me'));
    await tester.pumpAndSettle();
    expect(repository.ideas, ['', '']);
    expect(result?.id, 'own-1');
  });
}
