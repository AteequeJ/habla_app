import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// A run of message text: either a word (tappable) or the punctuation/space between words.
class TextToken {
  const TextToken(this.text, {required this.isWord});
  final String text;
  final bool isWord;

  @override
  bool operator ==(Object other) => other is TextToken && other.text == text && other.isWord == isWord;
  @override
  int get hashCode => Object.hash(text, isWord);
  @override
  String toString() => isWord ? '[$text]' : text;
}

// Same definition of a word as the server's lookup (letters incl. accents/ñ, plus combining marks).
final _word = RegExp(r'[\p{L}\p{M}]+', unicode: true);

/// Splits [text] into words and the separators between them, preserving every character.
List<TextToken> tokenize(String text) {
  final out = <TextToken>[];
  var pos = 0;
  for (final m in _word.allMatches(text)) {
    if (m.start > pos) out.add(TextToken(text.substring(pos, m.start), isWord: false));
    out.add(TextToken(m.group(0)!, isWord: true));
    pos = m.end;
  }
  if (pos < text.length) out.add(TextToken(text.substring(pos), isWord: false));
  return out;
}

/// Message text where every Spanish word can be tapped.
class TappableSpanishText extends StatefulWidget {
  const TappableSpanishText({
    super.key,
    required this.text,
    required this.style,
    required this.onWordTap,
    this.underline = false,
    this.highlighted,
  });

  final String text;
  final TextStyle? style;
  final void Function(String word) onWordTap;

  /// Dotted underline on words, a hint for beginners that words are tappable.
  final bool underline;

  /// Lowercase word to highlight (the one whose sheet is open).
  final String? highlighted;

  @override
  State<TappableSpanishText> createState() => _TappableSpanishTextState();
}

class _TappableSpanishTextState extends State<TappableSpanishText> {
  late List<TextToken> _tokens;
  final _recognizers = <TapGestureRecognizer>[];

  @override
  void initState() {
    super.initState();
    _build();
  }

  @override
  void didUpdateWidget(TappableSpanishText old) {
    super.didUpdateWidget(old);
    // Recognizers read widget.onWordTap when tapped, so only new text needs new recognizers.
    if (old.text != widget.text) _build();
  }

  void _build() {
    _disposeRecognizers();
    _tokens = tokenize(widget.text);
    for (final t in _tokens) {
      if (t.isWord) {
        _recognizers.add(TapGestureRecognizer()..onTap = () => widget.onWordTap(t.text));
      }
    }
  }

  void _disposeRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.style?.color ?? DefaultTextStyle.of(context).style.color;
    final wordStyle = widget.underline
        ? TextStyle(
            decoration: TextDecoration.underline,
            decorationStyle: TextDecorationStyle.dotted,
            decorationColor: color?.withValues(alpha: 0.6),
          )
        : null;
    final highlight = TextStyle(backgroundColor: color?.withValues(alpha: 0.18));

    var i = 0;
    return Text.rich(
      TextSpan(
        style: widget.style,
        children: [
          for (final t in _tokens)
            if (!t.isWord)
              TextSpan(text: t.text)
            else
              TextSpan(
                text: t.text,
                recognizer: _recognizers[i++],
                mouseCursor: SystemMouseCursors.click,
                style: t.text.toLowerCase() == widget.highlighted
                    ? (wordStyle ?? const TextStyle()).merge(highlight)
                    : wordStyle,
              ),
        ],
      ),
    );
  }
}
