import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habla/features/conversation/domain/chat_message.dart';
import 'package:habla/features/conversation/presentation/tappable_spanish_text.dart';

List<String> _words(String s) => [for (final t in tokenize(s)) if (t.isWord) t.text];

void main() {
  group('tokenize', () {
    test('keeps accents, ñ and ü inside words; splits off ¿¡ and punctuation', () {
      expect(_words('¿Qué te pongo, señor? ¡Pingüino!'), ['Qué', 'te', 'pongo', 'señor', 'Pingüino']);
    });

    test('round-trips the exact text', () {
      const s = '¡Buenos días!  ¿Qué te pongo? — 3 cafés, vale.';
      expect(tokenize(s).map((t) => t.text).join(), s);
    });

    test('numbers are not words', () {
      expect(_words('Son 3 euros'), ['Son', 'euros']);
    });

    test('decomposed accents (e + combining mark) stay one word', () {
      expect(_words('café solo'), ['café', 'solo']);
    });
  });

  test('ChatMessage reads glosses from meta, keyed lowercase', () {
    final m = ChatMessage.fromJson({
      'id': 'm1',
      'role': 'assistant',
      'text': 'Tenemos café',
      'meta': {
        'translation': 'We have coffee',
        'glosses': [
          {'form': 'Tenemos', 'lemma': 'tener', 'pos': 'verb', 'translation': 'we have', 'meaning': '1st pl. present of tener'},
          {'form': 'broken'}, // missing translation: skipped
        ],
      },
    });
    expect(m.glosses.keys, ['tenemos']);
    expect(m.glosses['tenemos']!.lemma, 'tener');

    final more = m.withGloss(const Gloss(
        form: 'café', lemma: 'café', pos: 'noun', translation: 'coffee', meaning: ''));
    expect(more.glosses.keys, containsAll(['tenemos', 'café']));
    expect(more.text, m.text);
  });

  testWidgets('tapping a word reports that word', (tester) async {
    String? tapped;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: TappableSpanishText(
          text: '¿Qué te pongo?',
          style: const TextStyle(fontSize: 20),
          onWordTap: (w) => tapped = w,
        ),
      ),
    ));

    final rich = tester.widget<RichText>(find.byType(RichText));
    final spans = <TextSpan>[];
    rich.text.visitChildren((s) {
      if (s is TextSpan && s.recognizer != null) spans.add(s);
      return true;
    });
    expect(spans.map((s) => s.text), ['Qué', 'te', 'pongo']);

    (spans[2].recognizer! as TapGestureRecognizer).onTap!();
    expect(tapped, 'pongo');
  });

  group('hold and drag', () {
    const text = 'Te echo de menos, amigo';
    String? picked;

    Future<void> pump(WidgetTester tester, {String? highlighted}) => tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: ListView(children: [
              TappableSpanishText(
                text: text,
                style: const TextStyle(fontSize: 20),
                highlighted: highlighted,
                onWordTap: (w) => picked = w,
              ),
            ]),
          ),
        ));

    Offset at(WidgetTester tester, String word) {
      final p = tester.renderObject<RenderParagraph>(find.byType(RichText));
      final start = text.indexOf(word);
      final box = p
          .getBoxesForSelection(TextSelection(baseOffset: start, extentOffset: start + word.length))
          .first;
      return p.localToGlobal(box.toRect().center);
    }

    Future<void> drag(WidgetTester tester, String from, String to) async {
      picked = null;
      final g = await tester.startGesture(at(tester, from));
      await tester.pump(const Duration(milliseconds: 600));
      await g.moveTo(at(tester, to));
      await tester.pump();
      await g.up();
      await tester.pump();
    }

    testWidgets('selects the phrase in either direction', (tester) async {
      await pump(tester);
      await drag(tester, 'echo', 'menos');
      expect(picked, 'echo de menos');
      await drag(tester, 'amigo', 'echo');
      expect(picked, 'echo de menos, amigo');
    });

    testWidgets('a plain tap still picks one word', (tester) async {
      await pump(tester);
      picked = null;
      await tester.tapAt(at(tester, 'menos'));
      await tester.pump();
      expect(picked, 'menos');
    });

    testWidgets('highlights the phrase whose sheet is open', (tester) async {
      await pump(tester, highlighted: 'echo de menos');
      final lit = StringBuffer();
      tester.widget<RichText>(find.byType(RichText)).text.visitChildren((s) {
        if (s is TextSpan && s.style?.backgroundColor != null) lit.write(s.text);
        return true;
      });
      expect(lit.toString(), 'echo de menos');
    });
  });
}
