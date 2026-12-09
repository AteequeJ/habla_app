import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../conversation/data/conversation_repository.dart';
import '../../conversation/domain/chat_message.dart';
import '../../conversation/presentation/tappable_spanish_text.dart';
import '../../conversation/presentation/word_sheet.dart';
import '../../profile/data/profile_repository.dart';
import '../../profile/domain/cefr.dart';
import '../data/contacts_repository.dart';
import '../domain/contact.dart';
import 'chat_time.dart';

/// One ongoing text chat with a character.
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, required this.characterId, this.contact});
  final String characterId;

  /// For the header; looked up from the contacts list when not passed.
  final Contact? contact;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _messages = <ChatMessage>[];
  final _showTranslation = <String>{};

  /// (message id, lowercase word) whose word sheet is open, to highlight it.
  (String, String)? _openWord;

  String? _sessionId;
  String? _error;
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    _open();
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final chat = await ref.read(conversationRepositoryProvider).openChat(widget.characterId);
      if (!mounted) return;
      setState(() {
        _sessionId = chat.sessionId;
        _messages
          ..clear()
          ..addAll(chat.messages);
      });
      _scrollToEnd(jump: true);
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

    // Show the learner's message immediately; it's replaced by the saved copy (with corrections).
    final pending = ChatMessage(id: 'pending', isUser: true, text: text);
    setState(() {
      _busy = true;
      _error = null;
      _messages.add(pending);
      _input.clear();
    });
    _scrollToEnd();

    try {
      final saved = await ref.read(conversationRepositoryProvider).reply(sessionId, text);
      if (!mounted) return;
      setState(() {
        _messages
          ..remove(pending)
          ..addAll(saved);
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

  void _scrollToEnd({bool jump = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      final end = _scroll.position.maxScrollExtent;
      jump
          ? _scroll.jumpTo(end)
          : _scroll.animateTo(end, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final contact = widget.contact ??
        ref.watch(contactsProvider).value?.where((c) => c.id == widget.characterId).firstOrNull;
    // Beginners get a visible hint that words are tappable; higher levels lean on context first.
    final level = ref.watch(profileProvider).value?.level;
    final underlineWords = level == null || level.index <= Cefr.a2.index;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: theme.colorScheme.secondaryContainer,
              child: Text(contact?.avatarEmoji ?? '🙂', style: const TextStyle(fontSize: 18)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(contact == null ? '' : '${contact.name} ${contact.regionFlag}',
                      style: theme.textTheme.titleMedium),
                  Text(
                    _busy && _sessionId != null ? 'escribiendo…' : (contact?.relationship ?? ''),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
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
            Expanded(
              child: _sessionId == null && _error != null
                  ? _OpenError(message: _error!, onRetry: _open)
                  : _sessionId == null
                      ? const Center(child: CircularProgressIndicator())
                      : _messageList(underlineWords),
            ),
            if (_error != null && _sessionId != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
              ),
            _Composer(
              controller: _input,
              enabled: _sessionId != null && !_busy,
              onSend: _send,
            ),
          ],
        ),
      ),
    );
  }

  Widget _messageList(bool underlineWords) {
    final showTyping = _busy && _sessionId != null;
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      itemCount: _messages.length + (showTyping ? 1 : 0),
      itemBuilder: (_, i) {
        if (i == _messages.length) return const _TypingBubble();
        final m = _messages[i];
        final prev = i > 0 ? _messages[i - 1].createdAt : null;
        final at = m.createdAt;
        final newDay = at != null && (prev == null || !sameDay(prev, at));
        return Column(
          children: [
            if (newDay) _DaySeparator(label: chatDayLabel(at)),
            _Bubble(
              message: m,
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
            ),
          ],
        );
      },
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.message,
    required this.showTranslation,
    required this.underlineWords,
    this.highlightedWord,
    this.onWordTap,
    this.onToggleTranslation,
  });

  final ChatMessage message;
  final bool showTranslation;
  final bool underlineWords;
  final String? highlightedWord;
  final void Function(String word)? onWordTap;
  final VoidCallback? onToggleTranslation;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isUser = message.isUser;
    final fg = isUser ? scheme.onPrimary : scheme.onSurface;
    final textStyle = theme.textTheme.bodyLarge?.copyWith(color: fg);
    final at = message.createdAt;

    final text = onWordTap == null
        ? Text(message.text, style: textStyle)
        : TappableSpanishText(
            text: message.text,
            style: textStyle,
            onWordTap: onWordTap!,
            // The learner's own words are tappable too, but only the character's get the hint.
            underline: underlineWords && !isUser,
            highlighted: highlightedWord,
          );

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.8),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Column(
            crossAxisAlignment: isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              Material(
                color: isUser ? scheme.primary : scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16),
                  topRight: const Radius.circular(16),
                  bottomLeft: Radius.circular(isUser ? 16 : 4),
                  bottomRight: Radius.circular(isUser ? 4 : 16),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Align(alignment: Alignment.centerLeft, child: text),
                      if (showTranslation && message.translation != null) ...[
                        const SizedBox(height: 6),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            message.translation!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontStyle: FontStyle.italic,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 2),
                      Text(
                        message.isPending ? 'enviando…' : (at == null ? '' : clockTime(at)),
                        style: theme.textTheme.labelSmall?.copyWith(color: fg.withValues(alpha: 0.7)),
                      ),
                    ],
                  ),
                ),
              ),
              if (onToggleTranslation != null)
                TextButton.icon(
                  onPressed: onToggleTranslation,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    textStyle: theme.textTheme.labelSmall,
                  ),
                  icon: const Icon(Icons.translate, size: 14),
                  label: Text(showTranslation ? 'Hide translation' : 'Translate'),
                ),
              for (final c in message.corrections) _CorrectionCard(correction: c),
            ],
          ),
        ),
      ),
    );
  }
}

class _CorrectionCard extends StatelessWidget {
  const _CorrectionCard({required this.correction});
  final Correction correction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(children: [
              TextSpan(
                text: correction.original,
                style: const TextStyle(decoration: TextDecoration.lineThrough),
              ),
              const TextSpan(text: '  →  '),
              TextSpan(
                text: correction.corrected,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ]),
            style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onTertiaryContainer),
          ),
          const SizedBox(height: 2),
          Text(
            correction.explanation,
            style: theme.textTheme.bodySmall?.copyWith(color: scheme.onTertiaryContainer),
          ),
        ],
      ),
    );
  }
}

class _DaySeparator extends StatelessWidget {
  const _DaySeparator({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(label, style: theme.textTheme.labelSmall),
        ),
      ),
    );
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(16),
          ),
          child: const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
}

class _Composer extends StatelessWidget {
  const _Composer({required this.controller, required this.enabled, required this.onSend});
  final TextEditingController controller;
  final bool enabled;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                enabled: enabled,
                textInputAction: TextInputAction.send,
                textCapitalization: TextCapitalization.sentences,
                maxLength: 1000,
                minLines: 1,
                maxLines: 4,
                onSubmitted: (_) => onSend(),
                decoration: InputDecoration(
                  hintText: 'Escribe un mensaje…',
                  counterText: '',
                  isDense: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              onPressed: enabled ? onSend : null,
              icon: const Icon(Icons.send),
              tooltip: 'Send',
            ),
          ],
        ),
      );
}

class _OpenError extends StatelessWidget {
  const _OpenError({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
            ],
          ),
        ),
      );
}
