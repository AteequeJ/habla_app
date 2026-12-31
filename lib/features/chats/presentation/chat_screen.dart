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
      final turn = await ref.read(conversationRepositoryProvider).reply(sessionId, text);
      final saved = turn.messages;
      if (!mounted) return;
      ref.invalidate(practiceProvider);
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
    final typing = _busy && _sessionId != null;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 72,
        leadingWidth: 68,
        leading: const Padding(padding: EdgeInsets.only(left: 12), child: Center(child: BackCircleButton())),
        titleSpacing: 4,
        title: Row(
          children: [
            PastelAvatar(
              emoji: contact?.avatarEmoji ?? '🙂',
              color: contact?.color ?? AppColors.surfaceHigh,
              size: 44,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(contact == null ? '' : '${contact.name} ${contact.regionFlag}',
                      style: theme.textTheme.titleMedium),
                  Text(
                    typing ? 'escribiendo…' : (contact?.relationship ?? ''),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: typing ? AppColors.lime : AppColors.textMuted,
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
            Expanded(
              child: _sessionId == null && _error != null
                  ? ErrorRetry(message: _error!, onRetry: _open)
                  : _sessionId == null
                      ? const Center(child: CircularProgressIndicator())
                      : _messageList(underlineWords, contact?.region ?? 'es-ES'),
            ),
            if (_error != null && _sessionId != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
              ),
            MessageComposer(
              controller: _input,
              enabled: _sessionId != null && !_busy,
              onSend: _send,
              region: contact?.region ?? 'es-ES',
            ),
          ],
        ),
      ),
    );
  }

  Widget _messageList(bool underlineWords, String region) {
    final showTyping = _busy && _sessionId != null;
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      itemCount: _messages.length + (showTyping ? 1 : 0),
      itemBuilder: (_, i) {
        if (i == _messages.length) return const TypingBubble();
        final m = _messages[i];
        final prev = i > 0 ? _messages[i - 1].createdAt : null;
        final at = m.createdAt;
        final newDay = at != null && (prev == null || !sameDay(prev, at));
        return Column(
          children: [
            if (newDay) DaySeparator(label: chatDayLabel(at)),
            MessageBubble(
              message: m,
              underlineWords: underlineWords,
              region: region,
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
