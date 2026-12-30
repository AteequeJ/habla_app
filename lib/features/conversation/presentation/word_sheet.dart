import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets.dart';
import '../data/conversation_repository.dart';
import '../domain/chat_message.dart';

/// Bottom sheet for a tapped word or selected phrase: English translation, meaning in this sentence, base form,
/// and "Add to flashcards". Uses the gloss that came with the message, else looks it up.
Future<void> showWordSheet(
  BuildContext context, {
  required ChatMessage message,
  required String word,
  required void Function(Iterable<Gloss> glosses) onGlosses,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _WordSheet(message: message, word: word, onGlosses: onGlosses),
  );
}

class _WordSheet extends ConsumerStatefulWidget {
  const _WordSheet({required this.message, required this.word, required this.onGlosses});
  final ChatMessage message;
  final String word;

  /// Glosses fetched while the sheet was open, to keep on the message locally.
  final void Function(Iterable<Gloss> glosses) onGlosses;

  @override
  ConsumerState<_WordSheet> createState() => _WordSheetState();
}

enum _Save { idle, saving, saved }

class _WordSheetState extends ConsumerState<_WordSheet> {
  Gloss? _gloss;
  String? _error;

  /// More than one word was selected.
  late final _isPhrase = widget.word.contains(RegExp(r'\s'));
  _Save _save = _Save.idle;

  @override
  void initState() {
    super.initState();
    _gloss = widget.message.glosses[widget.word.toLowerCase()];
    if (_gloss == null) _lookup();
  }

  Future<void> _lookup() async {
    setState(() => _error = null);
    final repo = ref.read(conversationRepositoryProvider);
    final word = widget.word.toLowerCase();
    try {
      // Usually the message's glosses have been saved by now; fetch them all in one go.
      final saved = await repo.savedGlosses(widget.message.id);
      if (!mounted) return;
      if (saved.isNotEmpty) widget.onGlosses(saved);
      var g = saved.where((x) => x.form == word).firstOrNull;
      // Not there yet (or a word the dictionary pass skipped): look up just this word.
      g ??= await repo.lookup(widget.message.id, word);
      if (!mounted) return;
      widget.onGlosses([g]);
      setState(() => _gloss = g);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _addCard() async {
    final g = _gloss;
    if (g == null) return;
    setState(() => _save = _Save.saving);
    try {
      await ref
          .read(conversationRepositoryProvider)
          .addWordCard(gloss: g, sentence: widget.message.text);
      if (mounted) setState(() => _save = _Save.saved);
    } catch (e) {
      if (!mounted) return;
      setState(() => _save = _Save.idle);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not save the card. $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final g = _gloss;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(
                    widget.word,
                    style: _isPhrase ? theme.textTheme.titleLarge : theme.textTheme.headlineMedium,
                  )),
                if (g != null && g.pos != 'other') Pill(label: g.pos),
              ],
            ),
            const SizedBox(height: 12),
            if (g == null && _error == null)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (g == null)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
                  const SizedBox(height: 8),
                  OutlinedButton(onPressed: _lookup, child: const Text('Try again')),
                ],
              )
            else ...[
              Text(g.translation, style: theme.textTheme.titleLarge?.copyWith(
                color: theme.colorScheme.primary,
              )),
              if (g.meaning.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(g.meaning, style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.textMuted)),
              ],
              if (g.lemma.toLowerCase() != g.form) ...[
                const SizedBox(height: 8),
                Text.rich(TextSpan(children: [
                  const TextSpan(text: 'Base form: '),
                  TextSpan(text: g.lemma, style: const TextStyle(fontWeight: FontWeight.w600)),
                ]), style: theme.textTheme.bodySmall),
              ],
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _save == _Save.idle ? _addCard : null,
                  icon: Icon(_save == _Save.saved ? Icons.check : Icons.add),
                  label: Text(switch (_save) {
                    _Save.idle => _isPhrase ? 'Add phrase to flashcards' : 'Add "${g.lemma}" to flashcards',
                    _Save.saving => 'Saving…',
                    _Save.saved => 'In your flashcards',
                  }),
                ),
              ),
              if (!_isPhrase) ...[
                const SizedBox(height: 12),
                Text(
                  'Tip: hold a word and drag to translate a whole phrase.',
                  style: theme.textTheme.bodySmall?.copyWith(color: AppColors.textMuted),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
