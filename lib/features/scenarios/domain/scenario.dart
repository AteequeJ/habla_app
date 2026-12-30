import '../../profile/domain/cefr.dart';

/// How a scenario's level range compares to the learner's level, in display order.
enum ScenarioFit {
  yourLevel('Your level'),
  challenge('Challenge'),
  review('Review');

  const ScenarioFit(this.title);
  final String title;
}

class Scenario {
  const Scenario({
    required this.id,
    required this.title,
    required this.titleEs,
    required this.emoji,
    required this.goal,
    required this.cefrMin,
    required this.cefrMax,
    required this.characterId,
    required this.characterName,
    required this.region,
    this.isOwn = false,
  });

  final String id;
  final String title;
  final String titleEs;
  final String emoji;
  final String goal;
  final String cefrMin;
  final String cefrMax;
  final String characterId;
  final String characterName;
  final String region;

  /// Written by the AI for this learner, rather than a shared starter scene.
  final bool isOwn;

  String get levelLabel => cefrMin == cefrMax ? cefrMin : '$cefrMin–$cefrMax';

  /// Where this scene sits relative to the learner's [level].
  ScenarioFit fitFor(Cefr level) {
    final min = Cefr.tryParse(cefrMin)?.index ?? 0;
    final max = Cefr.tryParse(cefrMax)?.index ?? Cefr.values.length - 1;
    if (level.index < min) return ScenarioFit.challenge;
    if (level.index > max) return ScenarioFit.review;
    return ScenarioFit.yourLevel;
  }

  String get regionFlag => region == 'es-MX' ? '🇲🇽' : '🇪🇸';

  factory Scenario.fromJson(Map<String, dynamic> j) {
    final character = j['characters'] as Map<String, dynamic>;
    return Scenario(
      id: j['id'] as String,
      title: j['title'] as String,
      titleEs: j['title_es'] as String,
      emoji: j['emoji'] as String,
      goal: j['goal'] as String,
      cefrMin: j['cefr_min'] as String,
      cefrMax: j['cefr_max'] as String,
      characterId: j['character_id'] as String,
      characterName: character['name'] as String,
      region: character['region'] as String,
      isOwn: j['owner_id'] != null,
    );
  }
}
