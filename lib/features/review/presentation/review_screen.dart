import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fsrs/fsrs.dart' as fsrs;

import '../../../core/theme.dart';
import '../../../core/widgets.dart';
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
        toolbarHeight: 72,
        leadingWidth: 68,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: Center(
            child: session == null
                ? const BackCircleButton()
                : BackCircleButton(icon: Icons.close, tooltip: 'End review', onPressed: _finish),
          ),
        ),
        title: inSession
            ? ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: _index / session.length,
                  minHeight: 6,
                  color: AppColors.text,
                ),
              )
            : session == null
                ? const Text('Repasar')
                : null,
        actions: [
          if (inSession) ...[
            Pill(label: '${_index + 1} / ${session.length}'),
            const SizedBox(width: 8),
            IconButton(icon: const Icon(Icons.delete_outline), tooltip: 'Delete card', onPressed: _delete),
            const SizedBox(width: 12),
          ],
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
                  body: 'Nothing to review right now. You have ${c.total} ${c.total == 1 ? 'card' : 'cards'}; '
                      'they come back when it\'s time.',
                );
              }
              final batch = c.due < sessionSize ? c.due : sessionSize;
              return Column(
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
                    decoration: BoxDecoration(
                      color: AppColors.lime,
                      borderRadius: BorderRadius.circular(32),
                      border: Border.all(color: AppColors.ink, width: 1.5),
                    ),
                    child: Column(
                      children: [
                        Text(
                          '${c.due}',
                          style: theme.textTheme.displayLarge?.copyWith(
                            color: AppColors.ink,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          c.due == 1 ? 'card due' : 'cards due',
                          style: theme.textTheme.titleLarge?.copyWith(color: AppColors.ink),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'of ${c.total} in your deck',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: AppColors.ink.withValues(alpha: 0.6),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: loading ? null : onStart,
                      icon: const Icon(Icons.play_arrow_rounded),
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

    final cardColor = isWord ? AppColors.lavender : AppColors.pink;
    final ink = AppColors.ink;
    final muted = AppColors.ink.withValues(alpha: 0.6);
    const ratings = [
      (fsrs.Rating.again, 'Otra vez'),
      (fsrs.Rating.hard, 'Difícil'),
      (fsrs.Rating.good, 'Bien'),
      (fsrs.Rating.easy, 'Fácil'),
    ];

    Widget rate(int i) {
      final (rating, label) = ratings[i];
      return Expanded(
        child: _RateButton(
          label: label,
          interval: intervalLabel(intervals[rating]!),
          primary: rating == fsrs.Rating.good,
          onPressed: saving ? null : () => onRate(rating),
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
          child: Text(
            isWord ? 'What does it mean?' : 'You wrote this.\nHow do you say it correctly?',
            style: theme.textTheme.headlineSmall,
          ),
        ),
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: revealed ? null : onReveal,
            child: Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(32),
                border: Border.all(color: AppColors.ink, width: 1.5),
              ),
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        card.front,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineMedium?.copyWith(
                          color: ink,
                          fontWeight: FontWeight.w700,
                          decoration: isWord ? null : TextDecoration.lineThrough,
                          decorationColor: ink,
                        ),
                      ),
                      if (!isWord && card.context != null && card.context != card.front) ...[
                        const SizedBox(height: 12),
                        Text('“${card.context}”',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(fontStyle: FontStyle.italic, color: muted)),
                      ],
                      const SizedBox(height: 28),
                      if (!revealed)
                        Text('Tap to show the answer',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(color: muted))
                      else ...[
                        Divider(color: AppColors.ink.withValues(alpha: 0.2)),
                        const SizedBox(height: 20),
                        Text(
                          card.back,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineSmall?.copyWith(color: ink, fontWeight: FontWeight.w700),
                        ),
                        if (card.note != null && card.note!.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Text(card.note!,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium?.copyWith(color: ink)),
                        ],
                        if (isWord && card.context != null) ...[
                          const SizedBox(height: 16),
                          Text('“${card.context}”',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium?.copyWith(fontStyle: FontStyle.italic, color: muted)),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(error!, style: TextStyle(color: scheme.error)),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: revealed
              ? Column(
                  children: [
                    Row(children: [rate(0), const SizedBox(width: 10), rate(1)]),
                    const SizedBox(height: 10),
                    Row(children: [rate(2), const SizedBox(width: 10), rate(3)]),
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

/// One answer in the 2×2 grid: a grey pill (lime for "Bien") with the next interval under it.
class _RateButton extends StatelessWidget {
  const _RateButton({required this.label, required this.interval, required this.primary, this.onPressed});
  final String label;
  final String interval;
  final bool primary;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fg = primary ? AppColors.ink : AppColors.text;
    return Material(
      color: primary ? AppColors.lime : AppColors.surfaceHigh,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Column(
            children: [
              Text(label, style: theme.textTheme.titleMedium?.copyWith(color: fg)),
              Text(interval, style: theme.textTheme.labelMedium?.copyWith(color: fg.withValues(alpha: 0.6))),
            ],
          ),
        ),
      ),
    );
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
