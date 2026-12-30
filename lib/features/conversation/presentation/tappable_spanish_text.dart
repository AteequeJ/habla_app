import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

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

/// Message text where every Spanish word can be tapped, and holding a word then dragging selects
/// a phrase or sentence (words often mean something else together: "echar de menos").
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

  /// Called with the tapped word, or the selected phrase exactly as written in [text].
  final void Function(String word) onWordTap;

  /// Dotted underline on words, a hint for beginners that words are tappable.
  final bool underline;

  /// Lowercase word or phrase to highlight (the one whose sheet is open).
  final String? highlighted;

  @override
  State<TappableSpanishText> createState() => _TappableSpanishTextState();
}

class _TappableSpanishTextState extends State<TappableSpanishText> {
  late List<TextToken> _tokens;
  final _recognizers = <TapGestureRecognizer>[];
  final _textKey = GlobalKey();

  /// Where the hold started and where the finger is now, as word ranges; null when not selecting.
  TextRange? _anchor;
  TextRange? _focus;

  TextRange? get _selection {
    final a = _anchor, f = _focus;
    if (a == null || f == null) return null;
    return TextRange(start: a.start < f.start ? a.start : f.start, end: a.end > f.end ? a.end : f.end);
  }

  @override
  void initState() {
    super.initState();
    _build();
  }

  @override
  void didUpdateWidget(TappableSpanishText old) {
    super.didUpdateWidget(old);
    // Recognizers read widget.onWordTap when tapped, so only new text needs new recognizers.
    if (old.text != widget.text) {
      _anchor = _focus = null;
      _build();
    }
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

  /// The word under (or nearest to) a point on screen.
  TextRange? _wordAt(Offset global) {
    final box = _textKey.currentContext?.findRenderObject();
    if (box is! RenderParagraph) return null;
    final at = box.getPositionForOffset(box.globalToLocal(global)).offset;
    TextRange? best;
    var bestDistance = widget.text.length + 1;
    for (final m in _word.allMatches(widget.text)) {
      final distance = at < m.start ? m.start - at : (at > m.end ? at - m.end : 0);
      if (distance < bestDistance) {
        best = TextRange(start: m.start, end: m.end);
        bestDistance = distance;
      }
    }
    return best;
  }

  void _startSelection(LongPressStartDetails d) {
    final word = _wordAt(d.globalPosition);
    if (word == null) return;
    HapticFeedback.selectionClick();
    setState(() => _anchor = _focus = word);
  }

  void _extendSelection(LongPressMoveUpdateDetails d) {
    if (_anchor == null) return;
    final word = _wordAt(d.globalPosition);
    if (word == null || word == _focus) return;
    HapticFeedback.selectionClick();
    setState(() => _focus = word);
  }

  void _endSelection() {
    final selected = _selection;
    if (selected == null) return;
    setState(() => _anchor = _focus = null);
    widget.onWordTap(selected.textInside(widget.text));
  }

  /// The highlighted parts of the text: the live selection, else the word or phrase being looked up.
  List<TextRange> _highlights() {
    final selected = _selection;
    if (selected != null) return [selected];
    final target = widget.highlighted;
    if (target == null) return const [];
    final words = [
      for (final m in _word.allMatches(widget.text))
        if (m.group(0)!.toLowerCase() == target) TextRange(start: m.start, end: m.end),
    ];
    if (words.isNotEmpty) return words;
    final at = widget.text.toLowerCase().indexOf(target);
    return at == -1 ? const [] : [TextRange(start: at, end: at + target.length)];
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

    final highlights = _highlights();
    final spans = <TextSpan>[];
    var word = 0;
    var pos = 0;
    for (final t in _tokens) {
      final start = pos;
      pos += t.text.length;
      // Spaces and punctuation inside a selected phrase are highlighted too.
      final lit = highlights.any((h) => h.start <= start && pos <= h.end);
      final base = t.isWord ? wordStyle : null;
      spans.add(TextSpan(
        text: t.text,
        recognizer: t.isWord ? _recognizers[word++] : null,
        mouseCursor: t.isWord ? SystemMouseCursors.click : MouseCursor.defer,
        style: lit ? (base ?? const TextStyle()).merge(highlight) : base,
      ));
    }

    return GestureDetector(
      onLongPressStart: _startSelection,
      onLongPressMoveUpdate: _extendSelection,
      onLongPressEnd: (_) => _endSelection(),
      onLongPressCancel: () {
        if (_anchor != null) setState(() => _anchor = _focus = null);
      },
      child: Text.rich(key: _textKey, TextSpan(style: widget.style, children: spans)),
    );
  }
}
