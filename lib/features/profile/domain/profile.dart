import 'cefr.dart';

class Profile {
  const Profile({required this.userId, this.displayName, this.level, this.levelUpSince});

  final String userId;
  final String? displayName;

  /// Null until the learner picks a level (onboarding).
  final Cefr? level;

  /// When the level last changed or a level-up was declined, whichever is later: practice after
  /// this counts towards the next suggestion.
  final DateTime? levelUpSince;

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        userId: j['user_id'] as String,
        displayName: j['display_name'] as String?,
        level: Cefr.tryParse(j['cefr_level'] as String?),
        levelUpSince: _latest(j['level_updated_at'] as String?, j['level_up_snoozed_at'] as String?),
      );

  static DateTime? _latest(String? a, String? b) {
    final dates = [a, b].nonNulls.map(DateTime.parse).toList()..sort();
    return dates.lastOrNull;
  }
}
