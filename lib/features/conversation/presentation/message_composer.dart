import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/dictation.dart';
import '../../../core/speech.dart';
import '../../../core/theme.dart';

/// Text field, microphone and lime send button at the bottom of a chat. Speech is written into the
/// field for the learner to check; only the send button sends it.
class MessageComposer extends ConsumerStatefulWidget {
  const MessageComposer({
    super.key,
    required this.controller,
    required this.enabled,
    required this.onSend,
    this.hint = 'Escribe un mensaje…',
    this.region = 'es-ES',
  });
  final TextEditingController controller;
  final bool enabled;
  final VoidCallback onSend;
  final String hint;

  /// Accent to listen for: 'es-ES' or 'es-MX'.
  final String region;

  @override
  ConsumerState<MessageComposer> createState() => _MessageComposerState();
}

class _MessageComposerState extends ConsumerState<MessageComposer> {
  static const _maxLength = 1000;

  late final Dictation _dictation = ref.read(dictationProvider);
  bool _starting = false;
  bool _listening = false;

  @override
  void dispose() {
    if (_starting || _listening) _dictation.cancel();
    super.dispose();
  }

  void _end() {
    if (mounted) setState(() => _listening = false);
  }

  void _showProblem(DictationProblem problem) {
    if (!mounted) return;
    _end();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(problem.message)));
  }

  Future<void> _toggleMic() async {
    if (_listening) {
      _end();
      await _dictation.stop(); // keeps what was heard
      return;
    }
    if (_starting) return;
    setState(() => _starting = true);

    final field = widget.controller;
    final before = field.text.trimRight();
    // What we last wrote. If the field differs, the learner edited or sent it: leave it alone.
    var written = field.text;
    DictationProblem? problem;
    try {
      await ref.read(speakingProvider.notifier).stop(); // or the microphone hears it
      problem = await _dictation.start(
        region: widget.region,
        onText: (heard) {
          if (!mounted || field.text != written) return;
          final text = before.isEmpty ? heard : '$before $heard';
          written = text.length > _maxLength ? text.substring(0, _maxLength) : text;
          field.value = TextEditingValue(
            text: written,
            selection: TextSelection.collapsed(offset: written.length),
          );
        },
        onDone: _end,
        onProblem: _showProblem,
      );
    } catch (e) {
      debugPrint('Dictation failed to start: $e');
      problem = DictationProblem.failed;
    }
    if (!mounted) {
      await _dictation.cancel();
      return;
    }
    setState(() {
      _starting = false;
      _listening = problem == null;
    });
    if (problem != null) _showProblem(problem);
  }

  void _send() {
    if (_listening) {
      _dictation.cancel();
      _end();
    }
    widget.onSend();
  }

  @override
  Widget build(BuildContext context) {
    // Playing a message while dictating would record it as the learner's words.
    ref.listen(speakingProvider, (_, playing) {
      if (playing != null && _listening) {
        _dictation.stop();
        _end();
      }
    });

    return Padding(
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
                controller: widget.controller,
                enabled: widget.enabled,
                readOnly: _listening,
                textInputAction: TextInputAction.send,
                textCapitalization: TextCapitalization.sentences,
                maxLength: _maxLength,
                minLines: 1,
                maxLines: 4,
                onSubmitted: (_) => _send(),
                decoration: InputDecoration(
                  hintText: _listening ? 'Escuchando…' : widget.hint,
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
                onPressed: widget.enabled && !_starting ? _toggleMic : null,
                style: IconButton.styleFrom(
                  backgroundColor: _listening ? AppColors.pink : Colors.transparent,
                  foregroundColor: _listening ? AppColors.ink : AppColors.text,
                  disabledForegroundColor: AppColors.textMuted,
                ),
                icon: Icon(_listening ? Icons.stop_rounded : Icons.mic_none_rounded),
                tooltip: _listening ? 'Stop listening' : 'Speak',
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: IconButton(
                onPressed: widget.enabled ? _send : null,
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
}
