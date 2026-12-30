import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Why dictation couldn't start, or stopped early.
enum DictationProblem {
  notAllowed('Allow the microphone and speech recognition for Habla in your phone\'s settings to speak.'),
  noSpanish('Your phone has no Spanish speech recognition. Add Spanish in its language or keyboard settings.'),
  notHeard("Didn't catch that. Tap the microphone and try again."),
  failed('Speech recognition stopped working. Please try again.');

  const DictationProblem(this.message);
  final String message;
}

/// The phone's own speech recognition, for Spanish.
class Dictation {
  final _speech = SpeechToText();
  VoidCallback? _onDone;
  ValueChanged<DictationProblem>? _onProblem;

  /// Starts listening; asks for permission the first time. [onText] gets everything heard so far, each
  /// time it changes (a last correction can come just after [stop]). [onDone] runs when listening ends.
  Future<DictationProblem?> start({
    required String region,
    required ValueChanged<String> onText,
    required VoidCallback onDone,
    required ValueChanged<DictationProblem> onProblem,
  }) async {
    final ready = await _speech.initialize(
      onStatus: (status) {
        if (status == SpeechToText.doneStatus) _onDone?.call();
      },
      onError: (e) {
        debugPrint('Dictation error: ${e.errorMsg}');
        _onProblem?.call(switch (e.errorMsg) {
          'error_no_match' || 'error_speech_timeout' => DictationProblem.notHeard,
          'error_language_not_supported' || 'error_language_unavailable' => DictationProblem.noSpanish,
          _ => DictationProblem.failed,
        });
      },
      // Phone and wired microphones only, so Android doesn't also need Bluetooth permissions.
      options: [SpeechToText.androidNoBluetooth],
    );
    if (!ready) return DictationProblem.notAllowed;

    final locale = spanishLocale([for (final l in await _speech.locales()) l.localeId], region);
    if (locale == null) return DictationProblem.noSpanish;

    _onDone = onDone;
    _onProblem = onProblem;
    await _speech.listen(
      onResult: (r) => onText(r.recognizedWords),
      listenOptions: SpeechListenOptions(
        localeId: locale,
        listenMode: ListenMode.dictation,
        autoPunctuation: true,
        cancelOnError: true,
        // Learners pause to think, so wait longer than the usual second or two.
        pauseFor: const Duration(seconds: 5),
        listenFor: const Duration(seconds: 60),
      ),
    );
    return null;
  }

  Future<void> stop() => _speech.stop();

  /// Stops and drops anything not yet reported.
  Future<void> cancel() {
    _onDone = null;
    _onProblem = null;
    return _speech.cancel();
  }
}

final dictationProvider = Provider((ref) => Dictation());

/// The id in [available] for [region] ('es-ES' or 'es-MX'), else any Spanish one, else null.
/// Phones write them as 'es-ES' or 'es_ES'. Some Android phones list nothing; then [region] is tried.
String? spanishLocale(List<String> available, String region) {
  if (available.isEmpty) return region.replaceAll('-', '_');
  String normal(String id) => id.replaceAll('_', '-').toLowerCase();
  final spanish = available.where((id) => normal(id).split('-').first == 'es');
  return spanish.where((id) => normal(id) == region.toLowerCase()).firstOrNull ?? spanish.firstOrNull;
}
