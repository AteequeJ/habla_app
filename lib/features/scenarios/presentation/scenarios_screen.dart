import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme.dart';
import '../../../core/widgets.dart';
import '../../conversation/data/conversation_repository.dart';
import '../../home/presentation/home_header.dart';
import '../../profile/data/profile_repository.dart';
import '../../profile/domain/cefr.dart';
import '../../review/data/flashcards_repository.dart';
import '../data/scenario_repository.dart';
import '../domain/scenario.dart';
import 'new_scene_sheet.dart';

/// Home tab: guided role-play scenes, each with a goal, grouped by how they fit the learner's level.
class ScenariosScreen extends ConsumerWidget {
  const ScenariosScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scenarios = ref.watch(scenariosProvider);
    final level = ref.watch(profileProvider).value?.level;
    const header = HomeHeader(title: 'Escenas', subtitle: 'Role-play a situation and reach the goal.');

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: scenarios.when(
          loading: () => const Column(
            children: [header, Expanded(child: Center(child: CircularProgressIndicator()))],
          ),
          error: (e, _) => Column(
            children: [
              header,
              Expanded(
                child: ErrorRetry(
                  message: 'Could not load the scenes.\n$e',
                  onRetry: () => ref.invalidate(scenariosProvider),
                ),
              ),
            ],
          ),
          data: (list) {
            // Running index across sections, so the tilt keeps alternating down the page.
            var n = 0;
            Widget card(Scenario s) => _ScenarioCard(
                  scenario: s,
                  tilt: (n++).isEven ? -1 : 1,
                  onTap: () => _open(context, ref, s),
                  onDelete: s.isOwn ? () => _delete(context, ref, s) : null,
                );
            return RefreshIndicator(
              onRefresh: () => ref.refresh(scenariosProvider.future),
              child: ListView(
                // Room at the bottom for the floating tab bar.
                padding: const EdgeInsets.only(bottom: 120),
                children: [
                  header,
                  _NewSceneButton(
                    onTap: () async {
                      final scene = await showNewSceneSheet(context);
                      if (scene != null && context.mounted) await _open(context, ref, scene);
                    },
                  ),
                  if (level == null)
                    for (final s in list) card(s)
                  else
                    for (final fit in ScenarioFit.values)
                      ..._section(context, fit, level, list, card),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  /// A titled group of scenes ("Your level", "Challenge", "Review"); empty groups are skipped.
  List<Widget> _section(
    BuildContext context,
    ScenarioFit fit,
    Cefr level,
    List<Scenario> all,
    Widget Function(Scenario) card,
  ) {
    final items = all.where((s) => s.fitFor(level) == fit).toList();
    if (items.isEmpty) return const [];
    final theme = Theme.of(context);
    final hint = switch (fit) {
      ScenarioFit.yourLevel => 'Made for ${level.code}',
      ScenarioFit.challenge => 'Above ${level.code}: your partner will keep it simple',
      ScenarioFit.review => 'Below ${level.code}: your partner will make it richer',
    };
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(fit.title, style: theme.textTheme.titleLarge),
            const SizedBox(height: 2),
            Text(hint, style: theme.textTheme.bodySmall?.copyWith(color: AppColors.textMuted)),
          ],
        ),
      ),
      for (final s in items) card(s),
      const SizedBox(height: 12),
    ];
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, Scenario s) async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this scene?'),
        content: Text('"${s.titleEs}" will be removed from your scenes.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await ref.read(conversationRepositoryProvider).deleteScene(s.id);
      if (context.mounted) ref.invalidate(scenariosProvider);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _open(BuildContext context, WidgetRef ref, Scenario s) async {
    await context.push('/scenario', extra: s);
    ref.invalidate(cardCountsProvider); // corrections in the scene become cards
  }
}

class _NewSceneButton extends StatelessWidget {
  const _NewSceneButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: FilledButton.icon(
          onPressed: onTap,
          icon: const Icon(Icons.auto_awesome),
          label: const Text('New scene'),
        ),
      );
}

/// A pastel card, tilted slightly left or right, with the scene's emoji as its illustration.
class _ScenarioCard extends StatelessWidget {
  const _ScenarioCard({required this.scenario, required this.tilt, required this.onTap, this.onDelete});
  final Scenario scenario;

  /// -1 or 1: which way the card leans.
  final int tilt;
  final VoidCallback onTap;

  /// Only for the learner's own scenes.
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = scenario;
    final color = AppColors.pastelFor(s.id);
    final ink = theme.textTheme.bodyMedium?.copyWith(color: AppColors.ink);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Transform.rotate(
        angle: tilt * 1.2 * math.pi / 180,
        child: Material(
          color: color,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
            side: const BorderSide(color: AppColors.ink, width: 1.5),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Stack(
              children: [
                // The emoji, large and cropped by the card edge, stands in for an illustration.
                Positioned(
                  right: -14,
                  bottom: -18,
                  child: Transform.rotate(
                    angle: -tilt * 10 * math.pi / 180,
                    child: Text(s.emoji, style: const TextStyle(fontSize: 92)),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 20, 104, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.titleEs,
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: AppColors.ink,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(s.title, style: ink?.copyWith(color: AppColors.ink.withValues(alpha: 0.6))),
                      const SizedBox(height: 10),
                      Text(s.goal, style: ink, maxLines: 6, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          Pill(label: s.levelLabel, color: AppColors.ink, foreground: color),
                          if (s.isOwn)
                            Pill(label: 'Yours', color: AppColors.ink, foreground: color),
                          Pill(
                            label: '${s.regionFlag} ${s.characterName}',
                            color: Colors.white.withValues(alpha: 0.55),
                            foreground: AppColors.ink,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (onDelete != null)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: IconButton(
                      onPressed: onDelete,
                      tooltip: 'Delete scene',
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.55),
                        foregroundColor: AppColors.ink,
                      ),
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
