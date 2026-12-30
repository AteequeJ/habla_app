import '../../profile/domain/cefr.dart';

/// How close the learner is to being offered the next level.
class LevelUp {
  const LevelUp({required this.next, required this.scenes, required this.messages, required this.corrected});

  static const scenesNeeded = 3;
  static const maxCorrectedShare = 0.25;

  /// How many of the latest messages the correction rate looks at.
  static const recentMessages = 30;

  final Cefr next;

  /// Different scenes completed at the current level.
  final int scenes;

  /// Recent messages, and how many of them needed a correction.
  final int messages;
  final int corrected;

  bool get enoughScenes => scenes >= scenesNeeded;
  bool get fewCorrections => messages > 0 && corrected / messages < maxCorrectedShare;
  bool get ready => enoughScenes && fewCorrections;

  /// Null at the top level. [sessions] are completed scenes; [messages] the learner's latest ones.
  static LevelUp? fromRows({
    required Cefr level,
    required List<Map<String, dynamic>> sessions,
    required List<Map<String, dynamic>> messages,
  }) {
    if (level.index == Cefr.values.length - 1) return null;
    return LevelUp(
      next: Cefr.values[level.index + 1],
      scenes: {for (final s in sessions) s['scenario_id']}.length,
      messages: messages.length,
      corrected: messages.where((m) => (m['corrections'] as List?)?.isNotEmpty ?? false).length,
    );
  }
}
