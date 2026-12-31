import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets.dart';
import '../../conversation/data/conversation_repository.dart';
import '../../conversation/domain/chat_message.dart';
import '../../conversation/presentation/chat_widgets.dart';
import '../../conversation/presentation/message_composer.dart';
import '../../conversation/presentation/word_sheet.dart';
import '../../practice/data/practice_repository.dart';
import '../../profile/data/profile_repository.dart';
import '../../profile/domain/cefr.dart';
import '../domain/scenario.dart';

/// A role-play scene with a goal; a fresh session each time it is opened.
class ScenarioScreen extends ConsumerStatefulWidget {
  const ScenarioScreen({super.key, required this.scenario});
  final Scenario scenario;

  @override
  ConsumerState<ScenarioScreen> createState() => _ScenarioScreenState();
}

class _ScenarioScreenState extends ConsumerState<ScenarioScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _messages = <ChatMessage>[];
  final _showTranslation = <String>{};

  /// (message id, lowercase word) whose word sheet is open, to highlight it.
  (String, String)? _openWord;

  String? _sessionId;
  String? _error;
  bool _busy = true;
  bool _goalAchieved = false;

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
      final started = await ref.read(conversationRepositoryProvider).startScenario(widget.scenario.id);
      if (!mounted) return;
      setState(() {
        _sessionId = started.sessionId;
        _messages
          ..clear()
          ..addAll(started.messages);
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    final sessionId = _sessionId;
    if (text.isEmpty || sessionId == null || _busy) return;

    // Show the learner's line immediately; it is replaced by the saved copy (with corrections).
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
        _goalAchieved = turn.goalAchieved;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _messages.remove(pending);
        _input.text = text; // let them retry without retyping
        _error = e.toString();
      });
    } finally {
      if (mounted) setState(() => _busy = false);
      _scrollToEnd();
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

  Future<void> _openWordSheet(ChatMessage message, String word) async {
    setState(() => _openWord = (message.id, word.toLowerCase()));
    await showWordSheet(
      context,
      message: message,
      word: word,
      // Keep fetched glosses locally so later taps on this message are instant.
      onGlosses: (gs) => setState(() {
        final i = _messages.indexWhere((m) => m.id == message.id);
        if (i != -1) _messages[i] = _messages[i].withGlosses(gs);
      }),
    );
    if (mounted) setState(() => _openWord = null);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.scenario;
    final theme = Theme.of(context);
    final color = AppColors.pastelFor(s.id);
    // Beginners get a visible hint that words are tappable; higher levels lean on context first.
    final level = ref.watch(profileProvider).value?.level;
    final underlineWords = level == null || level.index <= Cefr.a2.index;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 72,
        leadingWidth: 68,
        leading: const Padding(
          padding: EdgeInsets.only(left: 12),
          child: Center(child: BackCircleButton()),
        ),
        titleSpacing: 4,
        title: Row(
          children: [
            PastelAvatar(emoji: s.emoji, color: color, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.titleEs, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleMedium),
                  Text(
                    _busy && _sessionId != null ? '${s.characterName} está escribiendo…' : '${s.regionFlag} ${s.characterName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: _busy && _sessionId != null ? AppColors.lime : AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            _GoalCard(goal: s.goal, color: color, achieved: _goalAchieved),
            Expanded(
              child: _sessionId == null && _error != null
                  ? ErrorRetry(message: _error!, onRetry: _start)
                  : _sessionId == null
                      ? const Center(child: CircularProgressIndicator())
                      : ListView.builder(
                          controller: _scroll,
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                          itemCount: _messages.length + (_busy ? 1 : 0),
                          itemBuilder: (_, i) {
                            if (i == _messages.length) return const TypingBubble();
                            final m = _messages[i];
                            return MessageBubble(
                              message: m,
                              showTime: false,
                              region: s.region,
                              underlineWords: underlineWords,
                              highlightedWord: _openWord?.$1 == m.id ? _openWord?.$2 : null,
                              onWordTap: m.isPending ? null : (w) => _openWordSheet(m, w),
                              showTranslation: _showTranslation.contains(m.id),
                              onToggleTranslation: m.translation == null
                                  ? null
                                  : () => setState(() {
                                        _showTranslation.contains(m.id)
                                            ? _showTranslation.remove(m.id)
                                            : _showTranslation.add(m.id);
                                      }),
                            );
                          },
                        ),
            ),
            if (_error != null && _sessionId != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
              ),
            if (_goalAchieved)
              _GoalBanner(onDone: () => Navigator.of(context).pop())
            else
              MessageComposer(
                controller: _input,
                enabled: _sessionId != null && !_busy,
                onSend: _send,
                region: s.region,
                hint: 'Escribe en español…',
              ),
          ],
        ),
      ),
    );
  }
}

/// The scene's goal, pinned under the header on the scene's pastel colour.
class _GoalCard extends StatelessWidget {
  const _GoalCard({required this.goal, required this.color, required this.achieved});
  final String goal;
  final Color color;
  final bool achieved;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(22)),
      child: Row(
        children: [
          Text(achieved ? '✅' : '🎯', style: const TextStyle(fontSize: 22)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  achieved ? 'GOAL COMPLETE' : 'YOUR GOAL',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: AppColors.ink.withValues(alpha: 0.6),
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1,
                  ),
                ),
                Text(goal, style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.ink)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GoalBanner extends StatelessWidget {
  const _GoalBanner({required this.onDone});
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.all(12),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      decoration: BoxDecoration(color: AppColors.surfaceHigh, borderRadius: BorderRadius.circular(28)),
      child: Column(
        children: [
          const Text('🎉', style: TextStyle(fontSize: 40)),
          const SizedBox(height: 6),
          Text('¡Lo lograste!', style: theme.textTheme.headlineSmall),
          Text(
            'You reached the goal of this scene.',
            style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.textMuted),
          ),
          const SizedBox(height: 16),
          SizedBox(width: double.infinity, child: FilledButton(onPressed: onDone, child: const Text('Done'))),
        ],
      ),
    );
  }
}
