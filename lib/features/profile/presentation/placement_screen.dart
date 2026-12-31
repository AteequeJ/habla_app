import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme.dart';
import '../../../core/widgets.dart';
import '../../conversation/data/conversation_repository.dart';
import '../../conversation/domain/chat_message.dart';
import '../../conversation/presentation/chat_widgets.dart';
import '../../conversation/presentation/message_composer.dart';
import '../../practice/data/practice_repository.dart';
import '../data/profile_repository.dart';
import '../domain/cefr.dart';

/// A short chat that finds the learner's level. Words can't be tapped or translated here, since
/// understanding the question is part of the answer.
class PlacementScreen extends ConsumerStatefulWidget {
  const PlacementScreen({super.key});

  @override
  ConsumerState<PlacementScreen> createState() => _PlacementScreenState();
}

class _PlacementScreenState extends ConsumerState<PlacementScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _messages = <ChatMessage>[];

  String? _sessionId;
  String? _error;
  bool _busy = true;
  Cefr? _placed;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final started = await ref.read(conversationRepositoryProvider).startPlacement();
      if (!mounted) return;
      setState(() {
        _sessionId = started.sessionId;
        _messages.addAll(started.messages);
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _send(String raw) async {
    final text = raw.trim();
    final sessionId = _sessionId;
    if (text.isEmpty || sessionId == null || _busy) return;

    final typed = _input.text;
    final pending = ChatMessage(id: 'pending', isUser: true, text: text);
    setState(() {
      _busy = true;
      _error = null;
      _messages.add(pending);
      _input.clear();
    });
    _scrollToEnd();
    try {
      final turn = await ref.read(conversationRepositoryProvider).reply(sessionId, text);
      if (!mounted) return;
      ref.invalidate(practiceProvider);
      setState(() {
        _messages
          ..remove(pending)
          ..addAll(turn.messages);
        _placed = turn.placedLevel;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _messages.remove(pending);
        _input.text = typed; // let them retry without retyping
        _error = e.toString();
      });
    } finally {
      if (mounted) setState(() => _busy = false);
      _scrollToEnd();
    }
  }

  Future<void> _accept(Cefr level) async {
    final userId = ref.read(currentUserIdProvider);
    if (userId == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(profileRepositoryProvider).setLevel(userId, level, source: LevelSource.placement);
      ref.invalidate(profileProvider);
      await ref.read(profileProvider.future);
      if (mounted) context.go('/');
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'Could not save your level. Please try again.';
        });
      }
    }
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final placed = _placed;
    final waiting = _busy && placed == null;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 72,
        leadingWidth: 68,
        leading: const Padding(
          padding: EdgeInsets.only(left: 12),
          child: Center(child: BackCircleButton()),
        ),
        titleSpacing: 4,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Find my level', style: theme.textTheme.titleMedium),
            Text(
              'Answer in Spanish as well as you can',
              style: theme.textTheme.bodySmall?.copyWith(color: AppColors.textMuted),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: _sessionId == null
            ? (_error != null
                ? ErrorRetry(message: _error!, onRetry: _start)
                : const Center(child: CircularProgressIndicator()))
            : Column(
                children: [
                  Expanded(
                    child: ListView.builder(
                      controller: _scroll,
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                      itemCount: _messages.length + (waiting ? 1 : 0),
                      itemBuilder: (_, i) => i == _messages.length
                          ? const TypingBubble()
                          : MessageBubble(
                              message: _messages[i],
                              showTranslation: false,
                              underlineWords: false,
                              showTime: false,
                            ),
                    ),
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
                    ),
                  if (placed != null)
                    _Result(
                      level: placed,
                      onAccept: _busy ? null : () => _accept(placed),
                      onChoose: _busy ? null : () => Navigator.of(context).maybePop(),
                    )
                  else ...[
                    TextButton(
                      onPressed: _busy ? null : () => _send('No sé.'),
                      child: const Text("I don't know this one"),
                    ),
                    MessageComposer(
                      controller: _input,
                      enabled: !_busy,
                      onSend: () => _send(_input.text),
                      hint: 'Escribe en español…',
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}

class _Result extends StatelessWidget {
  const _Result({required this.level, required this.onAccept, required this.onChoose});
  final Cefr level;
  final VoidCallback? onAccept;
  final VoidCallback? onChoose;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.all(12),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      decoration: BoxDecoration(color: AppColors.surfaceHigh, borderRadius: BorderRadius.circular(28)),
      child: Column(
        children: [
          Text('Your level: ${level.label}', textAlign: TextAlign.center, style: text.titleLarge),
          const SizedBox(height: 6),
          Text(
            level.canDo,
            textAlign: TextAlign.center,
            style: text.bodyMedium?.copyWith(color: AppColors.textMuted),
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: onAccept, child: Text('Start at ${level.code}')),
          TextButton(onPressed: onChoose, child: const Text('Choose a level myself')),
        ],
      ),
    );
  }
}
