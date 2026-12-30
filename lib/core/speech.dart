import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// The phone's built-in text-to-speech, for Spanish.
class SpanishVoice {
  final _tts = FlutterTts();
  bool _ready = false;

  /// [onDone] runs when speech finishes or fails, not when it is stopped.
  void listen(VoidCallback onDone) {
    _tts.setCompletionHandler(onDone);
    _tts.setErrorHandler((_) => onDone());
  }

  /// Speaks [text] in the accent of [region] ('es-ES' or 'es-MX') if the phone has it, else in any
  /// Spanish voice. Returns false if there is none.
  Future<bool> speak(String text, {required String region, required bool slow}) async {
    if (!_ready) {
      // Playback: audible even with the iPhone's silent switch on. Lowers other audio meanwhile.
      await _tts.setIosAudioCategory(
        IosTextToSpeechAudioCategory.playback,
        [IosTextToSpeechAudioCategoryOptions.duckOthers],
      );
      _ready = true;
    }
    for (final language in {region, 'es-ES', 'es-MX', 'es-US', 'es'}) {
      if (await _tts.isLanguageAvailable(language) != true) continue;
      await _tts.setLanguage(language);
      await _tts.setSpeechRate(slow ? 0.4 : 0.5); // 0.5 is normal speed on both platforms
      return await _tts.speak(text) == 1;
    }
    return false;
  }

  Future<void> stop() async => _tts.stop();
}

final spanishVoiceProvider = Provider((ref) => SpanishVoice());

/// The id of the message being spoken, or null. Speech stops when nothing on screen watches this.
class Speaking extends Notifier<String?> {
  @override
  String? build() {
    final voice = ref.watch(spanishVoiceProvider);
    voice.listen(() {
      if (ref.mounted) state = null;
    });
    ref.onDispose(voice.stop);
    return null;
  }

  Future<void> stop() async {
    state = null;
    await ref.read(spanishVoiceProvider).stop();
  }

  /// Starts [id], replacing anything playing; stops it if it is already playing.
  /// Returns false if the phone couldn't speak it.
  Future<bool> toggle(String id, String text, {required String region, required bool slow}) async {
    final voice = ref.read(spanishVoiceProvider);
    final wasPlaying = state == id;
    state = wasPlaying ? null : id;
    await voice.stop();
    // Another tap, or leaving the screen, may have happened while stopping.
    if (wasPlaying || !ref.mounted || state != id) return true;
    var started = false;
    try {
      started = await voice.speak(speakable(text), region: region, slow: slow);
    } catch (e) {
      debugPrint('Text-to-speech failed: $e');
    }
    if (!ref.mounted) {
      await voice.stop();
      return true;
    }
    if (!started && state == id) state = null;
    return started;
  }
}

final speakingProvider = NotifierProvider.autoDispose<Speaking, String?>(Speaking.new);

final _emoji = RegExp(
  // The lint doesn't accept these Unicode classes; test/listen_test.dart runs the pattern.
  // ignore: valid_regexps
  r'[\p{Extended_Pictographic}\p{Emoji_Modifier}\p{Regional_Indicator}\u{200D}\u{FE0F}\u{20E3}]+',
  unicode: true,
);

/// [text] without emojis, which voices would read out by name.
String speakable(String text) =>
    text.replaceAll(_emoji, ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
