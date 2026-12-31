import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme.dart';
import '../../../core/widgets.dart';
import '../../conversation/data/conversation_repository.dart';
import '../../home/presentation/home_header.dart';
import '../../review/data/flashcards_repository.dart';
import '../../scenarios/data/scenario_repository.dart';
import '../../scenarios/domain/scenario.dart';
import '../data/progress_repository.dart';
import '../domain/progress.dart';
import 'level_up_card.dart';

/// Home tab: practice totals, the learner's most corrected mistakes, and a checklist of scenes.
class ProgressScreen extends ConsumerWidget {
  const ProgressScreen({super.key});

  static const _maxWeakSpots = 5;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(progressProvider);
    const header = HomeHeader(title: 'Progreso', subtitle: 'What you can do, and what to work on.');

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: progress.when(
          loading: () => const Column(
            children: [header, Expanded(child: Center(child: CircularProgressIndicator()))],
          ),
          error: (e, _) => Column(
            children: [
              header,
              Expanded(
                child: ErrorRetry(
                  message: 'Could not load your progress.\n$e',
                  onRetry: () {
                    ref.invalidate(scenariosProvider);
                    ref.invalidate(progressProvider);
                  },
                ),
              ),
            ],
          ),
          data: (p) => p == null
              ? const SizedBox.shrink()
              : RefreshIndicator(
                  onRefresh: () => ref.refresh(progressProvider.future),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    // Room at the bottom for the floating tab bar.
                    padding: const EdgeInsets.only(bottom: 120),
                    children: [header, ..._content(context, ref, p)],
                  ),
                ),
        ),
      ),
    );
  }

  List<Widget> _content(BuildContext context, WidgetRef ref, Progress p) {
    final spots = p.weakSpots.take(_maxWeakSpots).toList();
    return [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Stat(value: p.messages, label: 'Messages sent', color: AppColors.mint),
              const SizedBox(width: 8),
              _Stat(value: p.daysPractised, label: 'Days practised', color: AppColors.lavender),
              const SizedBox(width: 8),
              _Stat(value: p.scenesAchieved, label: 'Scenes completed', color: AppColors.peach),
            ],
          ),
        ),
      ),
      if (p.levelUp != null) LevelUpCard(levelUp: p.levelUp!),
      const _SectionTitle('Weak spots', 'What you get corrected on most. Tap one for examples.'),
      if (spots.isEmpty)
        const _EmptyCard('No corrections yet. Chat or play a scene and they will show up here.')
      else
        _Group([
          for (final w in spots)
            _WeakSpotRow(
              spot: w,
              share: w.count / spots.first.count,
              onTap: () async {
                final scene = await showModalBottomSheet<Scenario>(
                  context: context,
                  useSafeArea: true,
                  isScrollControlled: true,
                  showDragHandle: true,
                  builder: (_) => _MistakesSheet(spot: w),
                );
                if (scene != null && context.mounted) await _openScene(context, ref, scene);
              },
            ),
        ]),
      _SectionTitle('I can…', '${p.scenesAchieved} of ${p.scenes.length} scenes completed'),
      _Group([
        for (final s in p.scenes)
          _SceneRow(
            scenario: s.scenario,
            status: s.status,
            onTap: () => _openScene(context, ref, s.scenario),
          ),
      ]),
    ];
  }

  Future<void> _openScene(BuildContext context, WidgetRef ref, Scenario scene) async {
    await context.push('/scenario', extra: scene);
    if (!context.mounted) return;
    ref.invalidate(progressProvider);
    ref.invalidate(cardCountsProvider); // corrections in the scene become cards
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, required this.color});
  final int value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(24)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('$value', style: text.headlineMedium?.copyWith(color: AppColors.ink)),
            ),
            const SizedBox(height: 4),
            Text(label, style: text.bodySmall?.copyWith(color: AppColors.ink)),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title, this.hint);
  final String title;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: text.titleLarge),
          const SizedBox(height: 2),
          Text(hint, style: text.bodySmall?.copyWith(color: AppColors.textMuted)),
        ],
      ),
    );
  }
}

/// Rows on one raised card.
class _Group extends StatelessWidget {
  const _Group(this.children);
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Card(clipBehavior: Clip.antiAlias, child: Column(children: children)),
      );
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard(this.message);
  final String message;

  @override
  Widget build(BuildContext context) => _Group([
        Padding(
          padding: const EdgeInsets.all(20),
          child: Text(message, style: const TextStyle(color: AppColors.textMuted)),
        ),
      ]);
}

class _WeakSpotRow extends StatelessWidget {
  const _WeakSpotRow({required this.spot, required this.share, required this.onTap});
  final WeakSpot spot;

  /// Bar length, relative to the most frequent weak spot (0–1).
  final double share;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(child: Text(spot.label, style: text.titleMedium)),
                Text('${spot.count}×', style: text.bodyMedium?.copyWith(color: AppColors.textMuted)),
              ],
            ),
            const SizedBox(height: 8),
            // The count above says the same thing, so screen readers can skip the bar.
            ExcludeSemantics(
              child: LinearProgressIndicator(
                value: share,
                minHeight: 6,
                borderRadius: BorderRadius.circular(3),
                color: AppColors.pink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SceneRow extends StatelessWidget {
  const _SceneRow({required this.scenario, required this.status, required this.onTap});
  final Scenario scenario;
  final SceneStatus status;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (icon, color, label) = switch (status) {
      SceneStatus.achieved => (Icons.check_circle, AppColors.lime, 'Completed'),
      SceneStatus.started => (Icons.timelapse, AppColors.peach, 'Started'),
      SceneStatus.notTried => (Icons.circle_outlined, AppColors.textMuted, 'Not tried yet'),
    };
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
      leading: Text(scenario.emoji, style: const TextStyle(fontSize: 26)),
      title: Text(scenario.title),
      subtitle: Text(
        '${scenario.levelLabel} · $label',
        style: const TextStyle(color: AppColors.textMuted),
      ),
      trailing: Icon(icon, color: color),
    );
  }
}

/// Recent corrections for one weak spot, and a way to practise it. Pops with the scene it creates.
class _MistakesSheet extends ConsumerWidget {
  const _MistakesSheet({required this.spot});
  final WeakSpot spot;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final mistakes = ref.watch(recentMistakesProvider(spot.category));
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
        children: [
          Text(spot.label, style: text.headlineSmall),
          const SizedBox(height: 16),
          if (spot.canPractise) ...[
            _PractiseButton(category: spot.category),
            const SizedBox(height: 24),
          ],
          ...mistakes.when(
            loading: () => const [Center(child: CircularProgressIndicator())],
            error: (e, _) => [
              ErrorRetry(
                message: 'Could not load your corrections.\n$e',
                onRetry: () => ref.invalidate(recentMistakesProvider(spot.category)),
              ),
            ],
            data: (list) => [
              if (list.isEmpty) const Text('No examples saved.'),
              for (final m in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        m.original,
                        style: text.bodyMedium?.copyWith(
                          color: AppColors.textMuted,
                          decoration: TextDecoration.lineThrough,
                        ),
                      ),
                      Text(m.corrected, style: text.titleMedium?.copyWith(color: AppColors.lime)),
                      if (m.explanation?.isNotEmpty ?? false) ...[
                        const SizedBox(height: 4),
                        Text(m.explanation!, style: text.bodyMedium),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Has the AI write a scene around this kind of mistake, then closes the sheet with it.
class _PractiseButton extends ConsumerStatefulWidget {
  const _PractiseButton({required this.category});
  final String category;

  @override
  ConsumerState<_PractiseButton> createState() => _PractiseButtonState();
}

class _PractiseButtonState extends ConsumerState<_PractiseButton> {
  bool _busy = false;
  String? _error;

  Future<void> _create() async {
    // Outlives the sheet: if it's dismissed while waiting, the scene is still saved and must be listed.
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final scene =
          await ref.read(conversationRepositoryProvider).createScene('', focus: widget.category);
      container.invalidate(scenariosProvider);
      if (mounted) Navigator.of(context).pop(scene);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton.icon(
            onPressed: _busy ? null : _create,
            icon: const Icon(Icons.auto_awesome),
            label: Text(_busy ? 'Writing your scene…' : 'Practise this'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: const TextStyle(color: AppColors.error)),
          ],
        ],
      );
}
