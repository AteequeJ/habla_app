import '../../practice/domain/practice.dart';
import '../../scenarios/domain/scenario.dart';
import 'level_up.dart';

/// Mistake categories the tutor tags corrections with (`ERROR_CATEGORIES` in the converse function).
const _categoryLabels = {
  'ser_estar': 'Ser vs estar',
  'gender_agreement': 'Gender agreement',
  'number_agreement': 'Singular and plural',
  'verb_conjugation': 'Verb conjugation',
  'preterite_imperfect': 'Preterite vs imperfect',
  'subjunctive': 'Subjunctive',
  'por_para': 'Por vs para',
  'prepositions': 'Prepositions',
  'articles': 'Articles',
  'pronouns': 'Pronouns',
  'word_order': 'Word order',
  'vocabulary': 'Word choice',
  'spelling_accents': 'Spelling and accents',
  'register': 'Tú vs usted',
};

/// How often the learner has been corrected on one kind of mistake.
class WeakSpot {
  const WeakSpot({required this.category, required this.count});
  final String category;
  final int count;

  String get label => _categoryLabels[category] ?? 'Other';

  /// 'Other' mistakes have nothing in common to build a scene around.
  bool get canPractise => _categoryLabels.containsKey(category);

  factory WeakSpot.fromJson(Map<String, dynamic> j) =>
      WeakSpot(category: j['category'] as String, count: j['count'] as int);
}

/// One past correction.
class Mistake {
  const Mistake({required this.original, required this.corrected, this.explanation});
  final String original;
  final String corrected;
  final String? explanation;

  factory Mistake.fromJson(Map<String, dynamic> j) => Mistake(
        original: j['original'] as String,
        corrected: j['corrected'] as String,
        explanation: j['explanation'] as String?,
      );
}

enum SceneStatus {
  notTried,
  started,
  achieved;

  static SceneStatus parse(String? bestResult) => switch (bestResult) {
        null => notTried,
        'achieved' => achieved,
        _ => started,
      };
}

class Progress {
  const Progress({
    required this.messages,
    required this.daysPractised,
    required this.weakSpots,
    required this.scenes,
    this.levelUp,
  });

  /// Messages the learner has sent, in chats and scenes.
  final int messages;
  final int daysPractised;

  /// Most corrected first.
  final List<WeakSpot> weakSpots;
  final List<({Scenario scenario, SceneStatus status})> scenes;

  /// Null without a level, or at the top one.
  final LevelUp? levelUp;

  int get scenesAchieved => scenes.where((s) => s.status == SceneStatus.achieved).length;

  /// Combines [practice] with rows from `error_profile` and `can_do_progress` with the scene list.
  factory Progress.fromRows({
    required Practice practice,
    required List<Map<String, dynamic>> errors,
    required List<Map<String, dynamic>> canDo,
    required List<Scenario> scenarios,
    LevelUp? levelUp,
  }) {
    final results = {for (final r in canDo) r['scenario_id'] as String: r['best_result'] as String};
    return Progress(
      levelUp: levelUp,
      messages: practice.totalMessages,
      daysPractised: practice.daysPractised,
      weakSpots: errors.map(WeakSpot.fromJson).where((w) => w.count > 0).toList()
        ..sort((a, b) => b.count.compareTo(a.count)),
      scenes: [
        for (final s in scenarios) (scenario: s, status: SceneStatus.parse(results[s.id])),
      ],
    );
  }
}
