import 'cefr.dart';

class Profile {
  const Profile({required this.userId, this.displayName, this.level});

  final String userId;
  final String? displayName;

  /// Null until the learner picks a level (onboarding).
  final Cefr? level;

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        userId: j['user_id'] as String,
        displayName: j['display_name'] as String?,
        level: Cefr.tryParse(j['cefr_level'] as String?),
      );
}
