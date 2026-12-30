import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/speech.dart';
import '../../../core/theme.dart';
import '../../profile/data/profile_repository.dart';
import '../../profile/domain/cefr.dart';

/// Reads a character's message aloud in their accent; slower for A1 and A2 learners.
class ListenButton extends ConsumerWidget {
  const ListenButton({super.key, required this.id, required this.text, required this.region});
  final String id;
  final String text;
  final String region;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playing = ref.watch(speakingProvider) == id;
    final level = ref.watch(profileProvider).value?.level;
    final color = playing ? AppColors.lime : AppColors.textMuted;

    return InkWell(
      onTap: () async {
        final messenger = ScaffoldMessenger.of(context);
        final ok = await ref.read(speakingProvider.notifier).toggle(
              id,
              text,
              region: region,
              slow: level == null || level.index <= Cefr.a2.index,
            );
        if (!ok) {
          messenger.showSnackBar(const SnackBar(
            content: Text("Couldn't play this. Check that a Spanish voice is installed in your phone's settings."),
          ));
        }
      },
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(playing ? Icons.stop_rounded : Icons.volume_up_rounded, size: 16, color: color),
            const SizedBox(width: 4),
            Text(
              playing ? 'Stop' : 'Listen',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(color: color),
            ),
          ],
        ),
      ),
    );
  }
}
