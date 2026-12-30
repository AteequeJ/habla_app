import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../conversation/data/conversation_repository.dart';
import '../data/scenario_repository.dart';
import '../domain/scenario.dart';

/// Asks for an idea and has the AI write a scene. Returns it, or null if dismissed.
Future<Scenario?> showNewSceneSheet(BuildContext context) => showModalBottomSheet<Scenario>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _NewSceneSheet(),
    );

class _NewSceneSheet extends ConsumerStatefulWidget {
  const _NewSceneSheet();

  @override
  ConsumerState<_NewSceneSheet> createState() => _NewSceneSheetState();
}

class _NewSceneSheetState extends ConsumerState<_NewSceneSheet> {
  final _idea = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _idea.dispose();
    super.dispose();
  }

  Future<void> _create(String idea) async {
    // Outlives the sheet: if it's dismissed while waiting, the scene is still saved and must be listed.
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final scene = await ref.read(conversationRepositoryProvider).createScene(idea);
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
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SingleChildScrollView(
      // Keeps the field and buttons above the keyboard.
      padding: EdgeInsets.fromLTRB(24, 0, 24, 24 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('New scene', style: text.headlineSmall),
          const SizedBox(height: 4),
          Text(
            'What do you want to practise? It will be written for your level.',
            style: text.bodyMedium?.copyWith(color: AppColors.textMuted),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _idea,
            enabled: !_busy,
            maxLength: 300, // MAX_SCENE_IDEA in the converse function
            minLines: 1,
            maxLines: 4,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(hintText: 'Returning a broken phone'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: const TextStyle(color: AppColors.error)),
          ],
          const SizedBox(height: 16),
          if (_busy)
            const SizedBox(
              height: 120,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Center(child: CircularProgressIndicator()),
                  SizedBox(height: 16),
                  Text('Writing your scene…'),
                ],
              ),
            )
          else ...[
            ValueListenableBuilder(
              valueListenable: _idea,
              builder: (_, value, _) => FilledButton(
                onPressed: value.text.trim().isEmpty ? null : () => _create(value.text.trim()),
                child: const Text('Create scene'),
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: () => _create(''), child: const Text('🎲  Surprise me')),
          ],
        ],
      ),
    );
  }
}
