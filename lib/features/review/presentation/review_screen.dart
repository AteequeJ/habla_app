import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fsrs/fsrs.dart' as fsrs;

import '../data/flashcards_repository.dart';
import '../domain/flashcard.dart';

/// "Repasar" tab: review due cards (tapped words + past mistakes) with FSRS scheduling.
class ReviewScreen extends ConsumerStatefulWidget {
  const ReviewScreen({super.key});

  @override
  ConsumerState<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends ConsumerState<ReviewScreen> {
  List<Flashcard>? _session; // null = not reviewing
  int _index = 0;
  bool _revealed = false;
  bool _saving = false;
  bool _loading = false;
  int _reviewed = 0;
  String? _error;

  Future<void> _start() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final cards = await ref.read(flashcardsRepositoryProvider).due();
      if (!mounted) return;
      setState(() {
        _session = cards;
        _index = 0;
        _reviewed = 0;
        _revealed = false;
      });
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not load your cards. $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _finish() {
    setState(() => _session = null);
    ref.invalidate(cardCountsProvider);
  }

  Future<void> _rate(fsrs.Rating rating) async {
    final session = _session!;
    final card = session[_index];
    setState(() => _saving = true);
    try {
      final saved = await ref.read(flashcardsRepositoryProvider).review(card, rating);
      if (!mounted) return;
      setState(() {
        _reviewed++;
        // Forgotten cards come back at the end of this session (FSRS makes them due in minutes).
        if (rating == fsrs.Rating.again) session.add(saved);
        _index++;
        _revealed = false;
      });
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not save. $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final card = _session![_index];
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this card?'),
        content: Text('"${card.front}" will be removed from your deck.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(flashcardsRepositoryProvider).delete(card.id);
      if (!mounted) return;
      setState(() {
        _session!.removeWhere((c) => c.id == card.id);
        _revealed = false;
      });
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not delete. $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    final inSession = session != null && _index < session.length;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Repasar'),
        leading: session == null
            ? null
            : IconButton(icon: const Icon(Icons.close), tooltip: 'End review', onPressed: _finish),
        actions: [
          if (inSession)
            IconButton(icon: const Icon(Icons.delete_outline), tooltip: 'Delete card', onPressed: _delete),
        ],
      ),
      body: SafeArea(
        child: session == null
            ? _Overview(loading: _loading, error: _error, onStart: _start)
            : inSession
                ? _CardView(
                    card: session[_index],
                    position: _index + 1,
                    count: session.length,
                    revealed: _revealed,
                    saving: _saving,
                    error: _error,
                    onReveal: () => setState(() => _revealed = true),
                    onRate: _rate,
                  )
                : _Done(reviewed: _reviewed, onDone: _finish),
      ),
    );
  }
}

class _Overview extends ConsumerWidget {
  const _Overview({required this.loading, required this.error, required this.onStart});
  final bool loading;
  final String? error;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final counts = ref.watch(cardCountsProvider);
    return RefreshIndicator(
      onRefresh: () => ref.refresh(cardCountsProvider.future),
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 32),
          counts.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Text('Could not load your cards.\n$e', textAlign: TextAlign.center),
            data: (c) {
              if (c.total == 0) {
                return _Message(
                  emoji: '🗂️',
                  title: 'No cards yet',
                  body: 'Tap a word in any chat and choose "Add to flashcards". '
                      'Your corrected mistakes are added here automatically.',
                );
              }
              if (c.due == 0) {
                return _Message(
                  emoji: '✅',
                  title: '¡Todo al día!',
                  body: 'Nothing to review right now. You have ${c.total} cards; '
                      'they come back when it\'s time.',
                );
              }
              final batch = c.due < sessionSize ? c.due : sessionSize;
              return Column(
                children: [
                  Text('${c.due}', style: theme.textTheme.displayMedium),
                  Text(c.due == 1 ? 'card due' : 'cards due', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text('of ${c.total} in your deck', style: theme.textTheme.bodySmall),
                  const SizedBox(height: 32),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: loading ? null : onStart,
                      icon: const Icon(Icons.play_arrow),
                      label: Text(loading ? 'Loading…' : 'Review $batch now'),
                    ),
                  ),
                ],
              );
            },
          ),
          if (error != null) ...[
            const SizedBox(height: 16),
            Text(error!, style: TextStyle(color: theme.colorScheme.error), textAlign: TextAlign.center),
          ],
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.emoji, required this.title, required this.body});
  final String emoji;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Text(emoji, style: const TextStyle(fontSize: 56)),
        const SizedBox(height: 12),
        Text(title, style: theme.textTheme.titleLarge, textAlign: TextAlign.center),
        const SizedBox(height: 8),
        Text(body, style: theme.textTheme.bodyMedium, textAlign: TextAlign.center),
      ],
    );
  }
}

class _CardView extends ConsumerWidget {
  const _CardView({
    required this.card,
    required this.position,
    required this.count,
    required this.revealed,
    required this.saving,
    required this.error,
    required this.onReveal,
    required this.onRate,
  });

  final Flashcard card;
  final int position;
  final int count;
  final bool revealed;
  final bool saving;
  final String? error;
  final VoidCallback onReveal;
  final void Function(fsrs.Rating) onRate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isWord = card.source == CardSource.word;
    final scheduler = ref.read(flashcardsRepositoryProvider).scheduler;
    final intervals = card.previewIntervals(scheduler, DateTime.now().toUtc());

    return Column(
      children: [
        LinearProgressIndicator(value: (position - 1) / count),
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: revealed ? null : onReveal,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    isWord ? 'What does it mean?' : 'You wrote this. How do you say it correctly?',
                    style: theme.textTheme.labelLarge?.copyWith(color: scheme.onSurfaceVariant),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  Text(
                    card.front,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineMedium?.copyWith(
                      color: isWord ? null : scheme.error,
                      decoration: isWord ? null : TextDecoration.lineThrough,
                    ),
                  ),
                  if (!isWord && card.context != null && card.context != card.front) ...[
                    const SizedBox(height: 12),
                    Text('“${card.context}”',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(fontStyle: FontStyle.italic)),
                  ],
                  const SizedBox(height: 32),
                  if (!revealed)
                    Text('Tap to show the answer',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant))
                  else ...[
                    const Divider(),
                    const SizedBox(height: 16),
                    Text(
                      card.back,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (card.note != null && card.note!.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(card.note!, textAlign: TextAlign.center, style: theme.textTheme.bodyMedium),
                    ],
                    if (isWord && card.context != null) ...[
                      const SizedBox(height: 16),
                      Text('“${card.context}”',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(fontStyle: FontStyle.italic)),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(error!, style: TextStyle(color: scheme.error)),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
          child: revealed
              ? Row(
                  children: [
                    for (final (rating, label) in const [
                      (fsrs.Rating.again, 'Otra vez'),
                      (fsrs.Rating.hard, 'Difícil'),
                      (fsrs.Rating.good, 'Bien'),
                      (fsrs.Rating.easy, 'Fácil'),
                    ])
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: _RateButton(
                            label: label,
                            interval: intervalLabel(intervals[rating]!),
                            primary: rating == fsrs.Rating.good,
                            onPressed: saving ? null : () => onRate(rating),
                          ),
                        ),
                      ),
                  ],
                )
              : SizedBox(
                  width: double.infinity,
                  child: FilledButton(onPressed: onReveal, child: const Text('Show answer')),
                ),
        ),
      ],
    );
  }
}

class _RateButton extends StatelessWidget {
  const _RateButton({required this.label, required this.interval, required this.primary, this.onPressed});
  final String label;
  final String interval;
  final bool primary;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final child = Column(
      mainAxisSize: MainAxisSize.min,
      children: [Text(label), Text(interval, style: Theme.of(context).textTheme.labelSmall)],
    );
    final style = ButtonStyle(padding: WidgetStateProperty.all(const EdgeInsets.symmetric(vertical: 10)));
    return primary
        ? FilledButton(onPressed: onPressed, style: style, child: child)
        : OutlinedButton(onPressed: onPressed, style: style, child: child);
  }
}

class _Done extends StatelessWidget {
  const _Done({required this.reviewed, required this.onDone});
  final int reviewed;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _Message(
              emoji: '🎉',
              title: '¡Buen trabajo!',
              body: 'You reviewed $reviewed ${reviewed == 1 ? 'card' : 'cards'}. '
                  'They\'ll come back right before you\'d forget them.',
            ),
            const SizedBox(height: 24),
            FilledButton(onPressed: onDone, child: const Text('Done')),
          ],
        ),
      );
}
