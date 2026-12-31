import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../profile/data/profile_repository.dart';
import '../domain/level_up.dart';

/// Offers the next level once the learner is ready; until then, shows what is left to do.
class LevelUpCard extends ConsumerStatefulWidget {
  const LevelUpCard({super.key, required this.levelUp});
  final LevelUp levelUp;

  @override
  ConsumerState<LevelUpCard> createState() => _LevelUpCardState();
}

class _LevelUpCardState extends ConsumerState<LevelUpCard> {
  bool _busy = false;

  Future<void> _save(Future<void> Function(ProfileRepository, String userId) change) async {
    final userId = ref.read(currentUserIdProvider);
    if (userId == null) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await change(ref.read(profileRepositoryProvider), userId);
      if (!mounted) return;
      ref.invalidate(profileProvider); // progress follows it
      await ref.read(profileProvider.future);
    } catch (e) {
      messenger.showSnackBar(const SnackBar(content: Text('Could not save that. Please try again.')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final l = widget.levelUp;
    final ink = text.bodyMedium?.copyWith(color: l.ready ? AppColors.ink : AppColors.textMuted);
    final done = l.scenes.clamp(0, LevelUp.scenesNeeded);

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: l.ready ? AppColors.lime : AppColors.surface,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: l.ready
            ? [
                Text('Ready for ${l.next.code}?', style: text.titleLarge?.copyWith(color: AppColors.ink)),
                const SizedBox(height: 4),
                Text(
                  'You completed ${l.scenes} scenes with few corrections. '
                  'At ${l.next.code}, your chats and scenes get a little harder.',
                  style: ink,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _busy ? null : () => _save((r, id) => r.setLevel(id, l.next, source: LevelSource.auto)),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.ink,
                    foregroundColor: AppColors.lime,
                  ),
                  child: Text('Move to ${l.next.code}'),
                ),
                Center(
                  child: TextButton(
                    onPressed: _busy ? null : () => _save((r, id) => r.snoozeLevelUp(id)),
                    style: TextButton.styleFrom(foregroundColor: AppColors.ink),
                    child: const Text('Not yet'),
                  ),
                ),
              ]
            : [
                Text('Next level: ${l.next.code}', style: text.titleMedium),
                const SizedBox(height: 4),
                Text(
                  l.enoughScenes
                      ? 'Scenes done. Keep chatting: fewer than 1 in 4 recent messages should need a correction.'
                      : '$done of ${LevelUp.scenesNeeded} different scenes completed at your level',
                  style: ink,
                ),
                const SizedBox(height: 12),
                ExcludeSemantics(
                  child: LinearProgressIndicator(
                    value: done / LevelUp.scenesNeeded,
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ],
      ),
    );
  }
}
