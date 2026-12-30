import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habla/core/speech.dart';
import 'package:habla/features/conversation/domain/chat_message.dart';
import 'package:habla/features/conversation/presentation/chat_widgets.dart';
import 'package:habla/features/profile/data/profile_repository.dart';
import 'package:habla/features/profile/domain/cefr.dart';
import 'package:habla/features/profile/domain/profile.dart';

class _FakeVoice implements SpanishVoice {
  final spoken = <String>[];
  int stops = 0;
  bool hasVoice = true;
  late VoidCallback finish;

  @override
  void listen(VoidCallback onDone) => finish = onDone;

  @override
  Future<bool> speak(String text, {required String region, required bool slow}) async {
    spoken.add('$region ${slow ? 'slow' : 'normal'}: $text');
    return hasVoice;
  }

  @override
  Future<void> stop() async => stops++;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('speakable drops emojis but keeps Spanish text, digits and punctuation', () {
    expect(speakable('¡Hola! 😂👍🏽 ¿Qué tal, tía? 🇪🇸'), '¡Hola! ¿Qué tal, tía?');
    expect(speakable('Son 25 €, #1 👨‍👩‍👧 ☕️'), 'Son 25 €, #1');
    expect(speakable('💃🎉'), isEmpty);
  });

  late _FakeVoice voice;

  Future<void> pump(WidgetTester tester, {Cefr level = Cefr.a1, bool hasVoice = true}) async {
    voice = _FakeVoice()..hasVoice = hasVoice;
    MessageBubble bubble(String id, String text, {bool isUser = false}) => MessageBubble(
          message: ChatMessage(id: id, isUser: isUser, text: text),
          showTranslation: false,
          underlineWords: false,
          region: 'es-MX',
        );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          spanishVoiceProvider.overrideWithValue(voice),
          profileProvider.overrideWith((ref) async => Profile(userId: 'u', level: level)),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                bubble('1', 'Hola 👋'),
                bubble('2', 'Adiós'),
                bubble('3', 'Mi mensaje', isUser: true),
                bubble('4', '🎉'),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('plays one message at a time, in the accent, slowly for beginners', (tester) async {
    await pump(tester);
    expect(find.text('Listen'), findsNWidgets(2), reason: 'not on own or emoji-only messages');

    await tester.tap(find.text('Listen').first);
    await tester.pumpAndSettle();
    expect(voice.spoken, ['es-MX slow: Hola']);
    expect(find.text('Stop'), findsOneWidget);

    await tester.tap(find.text('Listen'));
    await tester.pumpAndSettle();
    expect(voice.spoken.last, 'es-MX slow: Adiós');
    expect(find.text('Stop'), findsOneWidget);

    voice.finish();
    await tester.pumpAndSettle();
    expect(find.text('Stop'), findsNothing);
  });

  testWidgets('tapping again stops, and leaving the screen stops', (tester) async {
    await pump(tester, level: Cefr.b1);
    await tester.tap(find.text('Listen').first);
    await tester.pumpAndSettle();
    expect(voice.spoken, ['es-MX normal: Hola']);
    await tester.tap(find.text('Stop'));
    await tester.pumpAndSettle();
    expect(find.text('Stop'), findsNothing);
    expect(voice.spoken, hasLength(1));

    await tester.tap(find.text('Listen').first);
    await tester.pumpAndSettle();
    final before = voice.stops;
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    expect(voice.stops, greaterThan(before));
  });

  testWidgets('explains when the phone has no Spanish voice', (tester) async {
    await pump(tester, hasVoice: false);
    await tester.tap(find.text('Listen').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Spanish voice'), findsOneWidget);
    expect(find.text('Stop'), findsNothing);
  });
}
