import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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

  @override
  void initState() {
    super.initState();
    _selected = ref.read(profileProvider).value?.level;
  }

  Future<void> _save() async {
    final level = _selected;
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
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !widget.onboarding,
        title: Text(widget.onboarding ? '¡Bienvenido!' : 'Your level'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Text(
                'How much Spanish do you know? Your conversation partner will match your level. '
                'You can change it any time.',
                style: theme.textTheme.bodyMedium,
              ),
            ),
            Expanded(
              child: RadioGroup<Cefr>(
                groupValue: _selected,
                onChanged: (v) => setState(() => _selected = v),
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    for (final level in Cefr.values)
                      Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: _selected == level
                                ? theme.colorScheme.primary
                                : theme.colorScheme.outlineVariant,
                            width: _selected == level ? 2 : 1,
                          ),
                        ),
                        child: RadioListTile<Cefr>(
                          value: level,
                          title: Text(level.label, style: theme.textTheme.titleMedium),
                          subtitle: Text(level.canDo),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
              ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _selected == null || _saving ? null : _save,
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
