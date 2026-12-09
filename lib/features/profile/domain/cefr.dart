/// CEFR levels A1–C2, in order, with learner-facing descriptions.
enum Cefr {
  a1('A1', 'Beginner', 'I can greet people, order food and drinks, and use numbers and simple phrases.'),
  a2('A2', 'Elementary', 'I can handle simple everyday tasks and talk about my background and recent past.'),
  b1('B1', 'Intermediate', 'I can get by when travelling, give opinions, and describe plans and experiences.'),
  b2('B2', 'Upper intermediate', 'I can discuss most topics fluently, argue a point, and understand native speakers.'),
  c1('C1', 'Advanced', 'I express myself fluently and precisely, including in work and social situations.'),
  c2('C2', 'Proficient', 'I understand virtually everything and can express fine shades of meaning.');

  const Cefr(this.code, this.name_, this.canDo);

  /// 'A1' … 'C2', as stored in the database.
  final String code;
  final String name_;
  final String canDo;

  String get label => '$code · $name_';

  static Cefr? tryParse(String? code) {
    for (final l in values) {
      if (l.code == code) return l;
    }
    return null;
  }
}
