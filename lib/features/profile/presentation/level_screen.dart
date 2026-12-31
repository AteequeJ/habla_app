import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme.dart';
import '../../../core/widgets.dart';
import '../data/profile_repository.dart';
import '../domain/cefr.dart';

/// Pick your Spanish level. Shown on first sign-in ([onboarding]) and from the home level chip.
class LevelScreen extends ConsumerStatefulWidget {
  const LevelScreen({super.key, this.onboarding = false});
  final bool onboarding;

  @override
  ConsumerState<LevelScreen> createState() => _LevelScreenState();
}

class _LevelScreenState extends ConsumerState<LevelScreen> {
  Cefr? _selected;
  bool _saving = false;
  String? _error;

  /// The learner's pick, else their current level (the profile may still be loading at first).
  Cefr? get _current => _selected ?? ref.read(profileProvider).value?.level;

  Future<void> _save() async {
    final level = _current;
    final userId = ref.read(currentUserIdProvider);
    if (level == null || userId == null) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(profileRepositoryProvider).setLevel(userId, level);
      ref.invalidate(profileProvider);
      await ref.read(profileProvider.future);
      if (!mounted) return;
      // During onboarding the router redirects home once the level is saved.
      if (!widget.onboarding && context.canPop()) context.pop();
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not save your level. $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    ref.watch(profileProvider); // rebuild when it loads, so the current level shows as selected
    final current = _current;
    return Scaffold(
      appBar: widget.onboarding
          ? null
          : AppBar(
              toolbarHeight: 72,
              leadingWidth: 68,
              leading: const Padding(
                padding: EdgeInsets.only(left: 12),
                child: Center(child: BackCircleButton()),
              ),
            ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(20, widget.onboarding ? 32 : 4, 20, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (widget.onboarding) ...[
                    Text('¡Bienvenido! 👋',
                        style: theme.textTheme.titleMedium?.copyWith(color: AppColors.lime)),
                    const SizedBox(height: 8),
                  ],
                  Text('How much Spanish\ndo you know?', style: theme.textTheme.headlineMedium),
                  const SizedBox(height: 8),
                  Text(
                    'Your conversation partners will match your level. You can change it any time.',
                    style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.textMuted),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                children: [
                  const _FindMyLevel(),
                  for (final level in Cefr.values)
                    _LevelOption(
                      level: level,
                      selected: current == level,
                      onTap: () => setState(() => _selected = level),
                    ),
                ],
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: current == null || _saving ? null : _save,
                  child: Text(_saving ? 'Saving…' : 'Continue'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Opens the placement chat, for learners who can't tell which level fits.
class _FindMyLevel extends StatelessWidget {
  const _FindMyLevel();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Material(
          color: AppColors.lavender,
          borderRadius: BorderRadius.circular(24),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            onTap: () => context.push('/placement'),
            contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
            textColor: AppColors.ink,
            iconColor: AppColors.ink,
            leading: const Text('💬', style: TextStyle(fontSize: 26)),
            title: const Text('Not sure? Find my level', style: TextStyle(fontWeight: FontWeight.w600)),
            subtitle: const Text('A short chat of up to 8 questions'),
            trailing: const Icon(Icons.arrow_forward),
          ),
        ),
      );
}

/// A round level badge joined to a pill with the level's name and what you can do at it.
class _LevelOption extends StatelessWidget {
  const _LevelOption({required this.level, required this.selected, required this.onTap});
  final Cefr level;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bg = selected ? AppColors.lime : AppColors.surfaceHigh;
    final fg = selected ? AppColors.ink : AppColors.text;
    final badge = AppColors.pastels[level.index % AppColors.pastels.length];

    return Semantics(
      selected: selected,
      button: true,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: GestureDetector(
          onTap: onTap,
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 60,
                height: 60,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: badge,
                  shape: BoxShape.circle,
                  border: Border.all(color: selected ? AppColors.lime : AppColors.background, width: 4),
                ),
                child: Text(
                  level.code,
                  style: theme.textTheme.titleMedium?.copyWith(color: AppColors.ink, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.fromLTRB(20, 12, 16, 12),
                  decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(30)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(level.name_, style: theme.textTheme.titleMedium?.copyWith(color: fg)),
                      const SizedBox(height: 2),
                      Text(
                        level.canDo,
                        style: theme.textTheme.bodySmall?.copyWith(color: fg.withValues(alpha: 0.7)),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
