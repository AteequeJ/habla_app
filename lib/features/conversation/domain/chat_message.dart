class Correction {
  const Correction({
    required this.original,
    required this.corrected,
    required this.explanation,
    required this.category,
  });

  final String original;
  final String corrected;
  final String explanation;
  final String category;

  factory Correction.fromJson(Map<String, dynamic> j) => Correction(
        original: j['original'] as String,
        corrected: j['corrected'] as String,
        explanation: j['explanation'] as String,
        category: j['category'] as String,
      );
}

/// Dictionary entry for one word or phrase as used in one message (tap-to-translate).
class Gloss {
  const Gloss({
    required this.form,
    required this.lemma,
    required this.pos,
    required this.translation,
    required this.meaning,
  });

  /// The word or phrase as it appears in the message, lowercase.
  final String form;

  /// Dictionary form, e.g. "poner" for "pongo".
  final String lemma;
  final String pos;
  final String translation;
  final String meaning;

  factory Gloss.fromJson(Map<String, dynamic> j) => Gloss(
        form: (j['form'] as String).toLowerCase(),
        lemma: j['lemma'] as String? ?? j['form'] as String,
        pos: j['pos'] as String? ?? 'other',
        translation: j['translation'] as String,
        meaning: j['meaning'] as String? ?? '',
      );
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.isUser,
    required this.text,
    this.translation,
    this.corrections = const [],
    this.glosses = const {},
    this.createdAt,
  });

  final String id;
  final bool isUser;
  final String text;
  final String? translation;
  final List<Correction> corrections;

  /// Known glosses, keyed by lowercase word or phrase.
  final Map<String, Gloss> glosses;

  /// When the server saved it (local time); null while pending.
  final DateTime? createdAt;

  /// Not yet saved by the server (shown optimistically while sending).
  bool get isPending => id == 'pending';

  ChatMessage withGloss(Gloss g) => withGlosses([g]);

  ChatMessage withGlosses(Iterable<Gloss> more) => ChatMessage(
        id: id,
        isUser: isUser,
        text: text,
        translation: translation,
        corrections: corrections,
        glosses: {...glosses, for (final g in more) g.form: g},
        createdAt: createdAt,
      );

  factory ChatMessage.fromJson(Map<String, dynamic> j) {
    final meta = (j['meta'] as Map?)?.cast<String, dynamic>() ?? const {};
    return ChatMessage(
      id: j['id'] as String,
      isUser: j['role'] == 'user',
      text: j['text'] as String,
      createdAt: DateTime.tryParse(j['created_at'] as String? ?? '')?.toLocal(),
      translation: meta['translation'] as String?,
      corrections: [
        for (final c in (meta['corrections'] as List? ?? const []))
          Correction.fromJson((c as Map).cast<String, dynamic>()),
      ],
      glosses: {
        for (final g in (meta['glosses'] as List? ?? const []))
          if (g is Map && g['form'] is String && g['translation'] is String)
            (g['form'] as String).toLowerCase(): Gloss.fromJson(g.cast<String, dynamic>()),
      },
    );
  }
}
