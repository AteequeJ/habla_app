import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/supabase.dart';
import '../../../core/theme.dart';
import '../../../core/widgets.dart';
import '../../practice/presentation/daily_goal.dart';
import '../../profile/data/profile_repository.dart';
import '../../review/data/flashcards_repository.dart';

/// Top of each home tab: a big title, the learner's level and cards due, and a menu.
/// It scrolls with the tab's list.
class HomeHeader extends ConsumerWidget {
  const HomeHeader({super.key, required this.title, this.subtitle});
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final level = ref.watch(profileProvider).value?.level;
    final dueCards = ref.watch(cardCountsProvider).value?.due ?? 0;

    Future<void> openReview() async {
      await context.push('/review');
      ref.invalidate(cardCountsProvider);
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (level != null)
                      Pill(
                        leading: const Text('🇪🇸'),
                        label: level.code,
                        onTap: () => context.push('/level'),
                      ),
                    const DailyGoalPill(),
                    Pill(
                      leading: const Icon(Icons.style_outlined),
                      label: dueCards > 0 ? '$dueCards por repasar' : 'Repasar',
                      color: dueCards > 0 ? AppColors.lime : null,
                      foreground: dueCards > 0 ? AppColors.ink : null,
                      onTap: openReview,
                    ),
                  ],
                ),
              ),
              _Menu(onReview: openReview),
            ],
          ),
          const SizedBox(height: 20),
          Text(title, style: theme.textTheme.displaySmall),
          if (subtitle != null) ...[
            const SizedBox(height: 6),
            Text(subtitle!, style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.textMuted)),
          ],
        ],
      ),
    );
  }
}

class _Menu extends ConsumerWidget {
  const _Menu({required this.onReview});
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context, WidgetRef ref) => PopupMenuButton<String>(
        tooltip: 'Menu',
        offset: const Offset(0, 56),
        style: IconButton.styleFrom(backgroundColor: AppColors.surfaceHigh),
        icon: const Icon(Icons.more_horiz),
        onSelected: (v) => switch (v) {
          'level' => context.push('/level'),
          'review' => onReview(),
          _ => ref.read(supabaseProvider).auth.signOut(),
        },
        itemBuilder: (_) => const [
          PopupMenuItem(
            value: 'level',
            child: ListTile(leading: Icon(Icons.school_outlined), title: Text('Change level')),
          ),
          PopupMenuItem(
            value: 'review',
            child: ListTile(leading: Icon(Icons.style_outlined), title: Text('Flashcards')),
          ),
          PopupMenuItem(
            value: 'signout',
            child: ListTile(leading: Icon(Icons.logout), title: Text('Sign out')),
          ),
        ],
      );
}
