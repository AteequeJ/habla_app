import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../chats/presentation/chat_time.dart';
import '../domain/chat_message.dart';
import 'tappable_spanish_text.dart';

/// One message in a chat or scene. The learner's messages are lime; the character's are grey.
class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    required this.showTranslation,
    required this.underlineWords,
    this.showTime = true,
    this.highlightedWord,
    this.onWordTap,
    this.onToggleTranslation,
  });

  final ChatMessage message;
  final bool showTranslation;
  final bool underlineWords;
  final bool showTime;
  final String? highlightedWord;
  final void Function(String word)? onWordTap;
  final VoidCallback? onToggleTranslation;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isUser = message.isUser;
    final fg = isUser ? AppColors.ink : AppColors.text;
    final textStyle = theme.textTheme.bodyLarge?.copyWith(color: fg, height: 1.35);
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

    final time = message.isPending ? 'enviando…' : (showTime && at != null ? clockTime(at) : null);

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.8),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            crossAxisAlignment: isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: isUser ? AppColors.lime : AppColors.surfaceHigh,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(22),
                    topRight: const Radius.circular(22),
                    bottomLeft: Radius.circular(isUser ? 22 : 6),
                    bottomRight: Radius.circular(isUser ? 6 : 22),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 11, 16, 9),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Align(alignment: Alignment.centerLeft, child: text),
                      if (showTranslation && message.translation != null) ...[
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            message.translation!,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontStyle: FontStyle.italic,
                              color: fg.withValues(alpha: 0.65),
                            ),
                          ),
                        ),
                      ],
                      if (time != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          time,
                          style: theme.textTheme.labelSmall?.copyWith(color: fg.withValues(alpha: 0.5)),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (onToggleTranslation != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4, left: 4),
                  child: InkWell(
                    onTap: onToggleTranslation,
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.translate, size: 14, color: AppColors.textMuted),
                          const SizedBox(width: 4),
                          Text(
                            showTranslation ? 'Hide translation' : 'Translate',
                            style: theme.textTheme.labelMedium?.copyWith(color: AppColors.textMuted),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              for (final c in message.corrections) CorrectionCard(correction: c),
            ],
          ),
        ),
      ),
    );
  }
}

/// A fix for the learner's message, on a pink card under it.
class CorrectionCard extends StatelessWidget {
  const CorrectionCard({super.key, required this.correction});
  final Correction correction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(color: AppColors.pink, borderRadius: BorderRadius.circular(20)),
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
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ]),
            style: theme.textTheme.bodyLarge?.copyWith(color: AppColors.ink),
          ),
          const SizedBox(height: 4),
          Text(
            correction.explanation,
            style: theme.textTheme.bodySmall?.copyWith(color: AppColors.ink.withValues(alpha: 0.75)),
          ),
        ],
      ),
    );
  }
}

/// "Today", "Yesterday"… between messages from different days.
class DaySeparator extends StatelessWidget {
  const DaySeparator({super.key, required this.label});
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(color: AppColors.textMuted),
            ),
          ),
        ),
      );
}

/// Three bouncing dots while the character is typing.
class TypingBubble extends StatefulWidget {
  const TypingBubble({super.key});

  @override
  State<TypingBubble> createState() => _TypingBubbleState();
}

class _TypingBubbleState extends State<TypingBubble> with SingleTickerProviderStateMixin {
  late final _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))
    ..repeat();

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          decoration: const BoxDecoration(
            color: AppColors.surfaceHigh,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(22),
              topRight: Radius.circular(22),
              bottomRight: Radius.circular(22),
              bottomLeft: Radius.circular(6),
            ),
          ),
          child: AnimatedBuilder(
            animation: _anim,
            builder: (_, _) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < 3; i++) _dot(i),
              ],
            ),
          ),
        ),
      );

  Widget _dot(int i) {
    // Each dot rises in turn: a triangle wave offset by a third of the cycle.
    final t = (_anim.value - i * 0.18) % 1.0;
    final lift = t < 0.3 ? (t < 0.15 ? t / 0.15 : (0.3 - t) / 0.15) : 0.0;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2.5),
      transform: Matrix4.translationValues(0, -4 * lift, 0),
      width: 7,
      height: 7,
      decoration: BoxDecoration(
        color: Color.lerp(AppColors.textMuted, AppColors.text, lift),
        shape: BoxShape.circle,
      ),
    );
  }
}

/// Text field and lime send button at the bottom of a chat.
class MessageComposer extends StatelessWidget {
  const MessageComposer({
    super.key,
    required this.controller,
    required this.enabled,
    required this.onSend,
    this.hint = 'Escribe un mensaje…',
  });
  final TextEditingController controller;
  final bool enabled;
  final VoidCallback onSend;
  final String hint;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Container(
          padding: const EdgeInsets.fromLTRB(4, 4, 6, 4),
          decoration: BoxDecoration(
            color: AppColors.surfaceHigh,
            borderRadius: BorderRadius.circular(30),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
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
                    hintText: hint,
                    counterText: '',
                    isDense: true,
                    filled: false, // the pill around it is the field's background
                    border: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: IconButton(
                  onPressed: enabled ? onSend : null,
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.lime,
                    foregroundColor: AppColors.ink,
                    disabledBackgroundColor: AppColors.surfaceHighest,
                    disabledForegroundColor: AppColors.textMuted,
                  ),
                  icon: const Icon(Icons.arrow_upward_rounded),
                  tooltip: 'Send',
                ),
              ),
            ],
          ),
        ),
      );
}
