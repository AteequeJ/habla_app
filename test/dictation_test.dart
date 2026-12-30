import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habla/core/dictation.dart';
import 'package:habla/core/speech.dart';
import 'package:habla/features/conversation/presentation/message_composer.dart';

class _FakeDictation implements Dictation {
  DictationProblem? startProblem;
  String? region;
  int stops = 0, cancels = 0;
  late ValueChanged<String> hear;
  late VoidCallback done;
  late ValueChanged<DictationProblem> fail;

  @override
  Future<DictationProblem?> start({
    required String region,
    required ValueChanged<String> onText,
    required VoidCallback onDone,
    required ValueChanged<DictationProblem> onProblem,
  }) async {
    this.region = region;
    hear = onText;
    done = onDone;
    fail = onProblem;
    return startProblem;
  }

  @override
  Future<void> stop() async => stops++;

  @override
  Future<void> cancel() async => cancels++;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SilentVoice implements SpanishVoice {
  @override
  void listen(VoidCallback onDone) {}
  @override
  Future<void> stop() async {}
  @override
  Future<bool> speak(String text, {required String region, required bool slow}) async => true;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('picks the accent, then any Spanish, in either id style', () {
    expect(spanishLocale(['en_US', 'es_MX', 'es_ES'], 'es-ES'), 'es_ES');
    expect(spanishLocale(['es-US', 'es-MX'], 'es-MX'), 'es-MX');
    expect(spanishLocale(['en-US', 'es-US'], 'es-ES'), 'es-US');
    expect(spanishLocale(['en-US', 'est-EE'], 'es-ES'), isNull, reason: 'Estonian is not Spanish');
    expect(spanishLocale([], 'es-MX'), 'es_MX');
  });

  late _FakeDictation dictation;
  late TextEditingController field;
  late List<String> sent;

  Future<void> pump(WidgetTester tester, {DictationProblem? startProblem}) async {
    dictation = _FakeDictation()..startProblem = startProblem;
    field = TextEditingController();
    sent = [];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dictationProvider.overrideWithValue(dictation),
          spanishVoiceProvider.overrideWithValue(_SilentVoice()),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: MessageComposer(
              controller: field,
              enabled: true,
              region: 'es-MX',
              onSend: () {
                sent.add(field.text);
                field.clear();
              },
            ),
          ),
        ),
      ),
    );
  }

  Future<void> tapMic(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Speak'));
    await tester.pumpAndSettle();
  }

  testWidgets('writes speech after typed text, and never sends it by itself', (tester) async {
    await pump(tester);
    await tester.enterText(find.byType(TextField), 'Hola,');
    await tapMic(tester);
    expect(dictation.region, 'es-MX');

    dictation.hear('quiero');
    dictation.hear('quiero un café');
    dictation.done();
    await tester.pumpAndSettle();
    expect(field.text, 'Hola, quiero un café');
    expect(find.byTooltip('Speak'), findsOneWidget);
    expect(sent, isEmpty);
  });

  testWidgets('late words after sending do not refill the field', (tester) async {
    await pump(tester);
    await tapMic(tester);
    dictation.hear('buenos días');
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();
    dictation.hear('buenos días señora');
    expect(sent, ['buenos días']);
    expect(field.text, isEmpty);
    expect(dictation.cancels, 1);
  });

  testWidgets('stopping keeps the text and accepts the last correction', (tester) async {
    await pump(tester);
    await tapMic(tester);
    dictation.hear('un te');
    await tester.tap(find.byTooltip('Stop listening'));
    await tester.pumpAndSettle();
    expect(dictation.stops, 1);
    dictation.hear('Un té.');
    expect(field.text, 'Un té.');
  });

  testWidgets('explains a refused permission and unheard speech', (tester) async {
    await pump(tester, startProblem: DictationProblem.notAllowed);
    await tapMic(tester);
    expect(find.text(DictationProblem.notAllowed.message), findsOneWidget);
    expect(find.byTooltip('Speak'), findsOneWidget);
  });

  testWidgets('an error or leaving the screen ends listening', (tester) async {
    await pump(tester);
    await tapMic(tester);
    dictation.fail(DictationProblem.notHeard);
    await tester.pumpAndSettle();
    expect(find.text(DictationProblem.notHeard.message), findsOneWidget);

    await tapMic(tester);
    await tester.pumpWidget(const SizedBox());
    expect(dictation.cancels, 1);
  });
}
