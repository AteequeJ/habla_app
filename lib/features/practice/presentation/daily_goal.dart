import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets.dart';
import '../../profile/data/profile_repository.dart';
import '../data/practice_repository.dart';
import '../domain/practice.dart';

/// Streak and today's messages, e.g. "3 · 4/10". Lime once the goal is met; opens the goal sheet.
class DailyGoalPill extends ConsumerWidget {
  const DailyGoalPill({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final practice = ref.watch(practiceProvider).value;
    if (practice == null) return const SizedBox.shrink();
    final now = DateTime.now();
    final met = practice.goalMetOn(now);
    final streak = practice.streak(now);
    final today = practice.messagesOn(now);
    return Semantics(
      label: '$streak day streak, $today of ${practice.goal} messages today',
      button: true,
      excludeSemantics: true,
      onTap: () => _open(context),
      child: Pill(
        leading: const Text('🔥'),
        label: met ? '$streak · ¡Hecho!' : '$streak · $today/${practice.goal}',
        color: met ? AppColors.lime : null,
        foreground: met ? AppColors.ink : null,
        onTap: () => _open(context),
      ),
    );
  }

  void _open(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => const _GoalSheet(),
      );
}

class _GoalSheet extends ConsumerStatefulWidget {
  const _GoalSheet();

  @override
  ConsumerState<_GoalSheet> createState() => _GoalSheetState();
}

class _GoalSheetState extends ConsumerState<_GoalSheet> {
  // The free plan allows 50 turns a day, so every goal can be reached.
  static const _goals = [5, 10, 20, 30];

  int? _saving;
  String? _error;

  Future<void> _setGoal(int goal) async {
    final userId = ref.read(currentUserIdProvider);
    if (userId == null || _saving != null) return;
    setState(() {
      _saving = goal;
      _error = null;
    });
    try {
      await ref.read(practiceRepositoryProvider).setGoal(userId, goal);
      if (!mounted) return;
      ref.invalidate(practiceProvider);
      await ref.read(practiceProvider.future);
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not save your goal. Please try again.');
    } finally {
      if (mounted) setState(() => _saving = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted = text.bodyMedium?.copyWith(color: AppColors.textMuted);
    final practice = ref.watch(practiceProvider).value;
    if (practice == null) return const SizedBox(height: 120);

    final now = DateTime.now();
    final today = practice.messagesOn(now);
    final streak = practice.streak(now);
    final left = practice.goal - today;
    final goal = _saving ?? practice.goal;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            streak == 0 ? 'Start a streak today' : '🔥 $streak-day streak',
            style: text.headlineSmall,
          ),
          const SizedBox(height: 4),
          Text(
            left <= 0
                ? 'Goal reached: $today messages today.'
                : '$today of ${practice.goal} messages today, $left to go.',
            style: muted,
          ),
          const SizedBox(height: 16),
          ExcludeSemantics(
            child: LinearProgressIndicator(
              value: (today / practice.goal).clamp(0, 1).toDouble(),
              minHeight: 10,
              borderRadius: BorderRadius.circular(5),
            ),
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final day in Practice.lastWeek(now))
                _Day(day: day, messages: practice.messagesOn(day), met: practice.goalMetOn(day)),
            ],
          ),
          const SizedBox(height: 28),
          Text('Daily goal', style: text.titleMedium),
          const SizedBox(height: 4),
          Text('Messages you send, in chats and scenes. Any practice keeps your streak.', style: muted),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final g in _goals)
                Semantics(
                  selected: g == goal,
                  child: Pill(
                    label: '$g a day',
                    color: g == goal ? AppColors.lime : null,
                    foreground: g == goal ? AppColors.ink : null,
                    onTap: g == goal ? null : () => _setGoal(g),
                  ),
                ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: const TextStyle(color: AppColors.error)),
          ],
        ],
      ),
    );
  }
}

/// One day of the last week: lime if the goal was met, outlined in lime if practised, else grey.
class _Day extends StatelessWidget {
  const _Day({required this.day, required this.messages, required this.met});
  final DateTime day;
  final int messages;
  final bool met;

  static const _letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
  static const _names = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

  @override
  Widget build(BuildContext context) => Semantics(
        label: '${_names[day.weekday - 1]}: $messages messages${met ? ', goal reached' : ''}',
        excludeSemantics: true,
        child: Column(
          children: [
            Text(
              _letters[day.weekday - 1],
              style: Theme.of(context).textTheme.labelMedium?.copyWith(color: AppColors.textMuted),
            ),
            const SizedBox(height: 6),
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: met ? AppColors.lime : AppColors.surfaceHigh,
                shape: BoxShape.circle,
                border: messages > 0 ? Border.all(color: AppColors.lime, width: 2) : null,
              ),
              child: met ? const Icon(Icons.check, size: 18, color: AppColors.ink) : null,
            ),
          ],
        ),
      );
}
