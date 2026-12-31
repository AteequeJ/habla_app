import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:habla/features/conversation/data/conversation_repository.dart';
import 'package:habla/features/conversation/domain/chat_message.dart';
import 'package:habla/features/profile/data/profile_repository.dart';
import 'package:habla/features/profile/domain/cefr.dart';
import 'package:habla/features/profile/presentation/placement_screen.dart';

ChatMessage _msg(String id, String text, {bool isUser = false}) =>
    ChatMessage(id: id, isUser: isUser, text: text);

class _FakeConversation implements ConversationRepository {
  final sent = <String>[];
  bool fail = false;

  @override
  Future<OpenedChat> startPlacement() async => OpenedChat('s', [_msg('q1', '¿Cómo te llamas?')]);

  @override
  Future<Turn> reply(String sessionId, String text) async {
    if (fail) throw const ConversationException('The tutor is busy right now.');
    sent.add(text);
    final mine = _msg('a${sent.length}', text, isUser: true);
    return sent.length == 1
        ? Turn([mine, _msg('q2', '¿Qué hiciste ayer?')])
        : Turn([mine], placedLevel: Cefr.a2);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeProfiles implements ProfileRepository {
  final calls = <String>[];

  @override
  Future<void> setLevel(String userId, Cefr level, {LevelSource source = LevelSource.self}) async =>
      calls.add('${level.code} ${source.name}');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _FakeConversation conversation;
  late _FakeProfiles profiles;

  Future<void> pump(WidgetTester tester) async {
    conversation = _FakeConversation();
    profiles = _FakeProfiles();
    final router = GoRouter(
      initialLocation: '/level',
      routes: [
        GoRoute(path: '/', builder: (_, _) => const Text('home')),
        GoRoute(
          path: '/level',
          builder: (context, _) =>
              TextButton(onPressed: () => context.push('/placement'), child: const Text('level screen')),
        ),
        GoRoute(path: '/placement', builder: (_, _) => const PlacementScreen()),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          conversationRepositoryProvider.overrideWithValue(conversation),
          profileRepositoryProvider.overrideWithValue(profiles),
          currentUserIdProvider.overrideWithValue('u'),
          profileProvider.overrideWith((ref) async => null),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.tap(find.text('level screen'));
    await tester.pumpAndSettle();
  }

  Future<void> answer(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();
  }

  testWidgets('asks until a level is found, then saves it and goes home', (tester) async {
    await pump(tester);
    await answer(tester, 'Me llamo Ana');
    expect(find.text('¿Qué hiciste ayer?'), findsOneWidget);
    expect(find.text('Translate'), findsNothing);

    await tester.tap(find.text("I don't know this one"));
    await tester.pumpAndSettle();
    expect(conversation.sent, ['Me llamo Ana', 'No sé.']);
    expect(find.text('Your level: A2 · Elementary'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(profiles.calls, isEmpty, reason: 'nothing is saved until accepted');

    await tester.tap(find.text('Start at A2'));
    await tester.pumpAndSettle();
    expect(profiles.calls, ['A2 placement']);
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('a failed answer can be retried; the result can be declined', (tester) async {
    await pump(tester);
    conversation.fail = true;
    await answer(tester, 'Me llamo Ana');
    expect(find.text('The tutor is busy right now.'), findsOneWidget);
    expect(find.text('Me llamo Ana'), findsOneWidget, reason: 'back in the text field');

    conversation.fail = false;
    await answer(tester, 'Me llamo Ana');
    await answer(tester, 'Ayer comí pan');
    await tester.tap(find.text('Choose a level myself'));
    await tester.pumpAndSettle();
    expect(find.text('level screen'), findsOneWidget);
    expect(profiles.calls, isEmpty);
  });
}
