import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase.dart';
import '../../profile/domain/cefr.dart';
import '../../scenarios/domain/scenario.dart';
import '../domain/chat_message.dart';

class ConversationException implements Exception {
  const ConversationException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// One learner turn: their saved message (with corrections) and the reply.
/// In a scenario, [goalAchieved] is true once the scene's goal has been met.
class Turn {
  const Turn(this.messages, {this.goalAchieved = false, this.placedLevel});
  final List<ChatMessage> messages;
  final bool goalAchieved;

  /// In a placement chat, the level found; null while there are more questions.
  final Cefr? placedLevel;
}

class OpenedChat {
  const OpenedChat(this.sessionId, this.messages);
  final String sessionId;
  final List<ChatMessage> messages;
}

/// Talks to the `converse` Edge Function, which owns all writes to sessions/messages.
class ConversationRepository {
  ConversationRepository(this._db);
  final SupabaseClient _db;

  /// The ongoing chat with a contact (created on first open, when the character says hi).
  /// Also marks the chat as read.
  Future<OpenedChat> openChat(String characterId) async {
    final data = await _invoke({'action': 'open_chat', 'character_id': characterId});
    return OpenedChat(data['session_id'] as String, _messages(data));
  }

  /// Starts a new role-play session for a scenario; returns it with the character's opening line.
  Future<OpenedChat> startScenario(String scenarioId) async {
    final data = await _invoke({'action': 'start', 'scenario_id': scenarioId});
    return OpenedChat(data['session_id'] as String, _messages(data));
  }

  /// Starts a short chat that finds the learner's level; answer with [reply].
  Future<OpenedChat> startPlacement() async {
    final data = await _invoke({'action': 'start_placement'});
    return OpenedChat(data['session_id'] as String, _messages(data));
  }

  /// Has the AI write a new scene at the learner's level; an empty [idea] means "surprise me".
  /// [focus] is a mistake category, such as 'ser_estar', to build the scene around.
  Future<Scenario> createScene(String idea, {String? focus}) async {
    final data = await _invoke({'action': 'create_scene', 'idea': idea, 'focus': ?focus});
    return Scenario.fromJson((data['scenario'] as Map).cast<String, dynamic>());
  }

  /// Removes one of the learner's own scenes from their list.
  Future<void> deleteScene(String scenarioId) =>
      _invoke({'action': 'delete_scene', 'scenario_id': scenarioId});

  /// Sends the learner's message; returns [their message with corrections, the character's reply].
  Future<Turn> reply(String sessionId, String text) async {
    final data = await _invoke({'action': 'reply', 'session_id': sessionId, 'text': text});
    return Turn(
      _messages(data),
      goalAchieved: data['goal_achieved'] == true,
      placedLevel: Cefr.tryParse(data['placed_level'] as String?),
    );
  }

  /// On app open: lets at most one character text first. Returns their id, or null.
  Future<String?> nudge() async {
    final data = await _invoke({'action': 'nudge'});
    return data['nudged'] as String?;
  }

  /// The glosses saved on a message so far (the server adds them just after a reply is sent).
  Future<List<Gloss>> savedGlosses(String messageId) async {
    final row = await _db.from('messages').select('meta').eq('id', messageId).maybeSingle();
    final list = ((row?['meta'] as Map?)?['glosses'] as List?) ?? const [];
    return [
      for (final g in list)
        if (g is Map && g['form'] is String && g['translation'] is String)
          Gloss.fromJson(g.cast<String, dynamic>()),
    ];
  }

  /// English translation + meaning of [word] (or a phrase) as used in message [messageId] (cached server-side).
  Future<Gloss> lookup(String messageId, String word) async {
    final data = await _invoke({'action': 'lookup', 'message_id': messageId, 'word': word});
    return Gloss.fromJson((data['gloss'] as Map).cast<String, dynamic>());
  }

  /// Saves a tapped word as a flashcard; a word already in the deck is left as is.
  Future<void> addWordCard({required Gloss gloss, required String sentence}) async {
    final userId = _db.auth.currentUser?.id;
    if (userId == null) throw const ConversationException('Sign in to save flashcards.');
    await _db.from('flashcards').upsert(
      {
        'user_id': userId,
        'front': gloss.lemma,
        'back': gloss.translation,
        'note': gloss.meaning,
        'context_sentence': sentence,
        'source': 'word',
      },
      onConflict: 'user_id,front',
      ignoreDuplicates: true,
    );
  }

  Future<Map<String, dynamic>> _invoke(Map<String, dynamic> body) async {
    try {
      final res = await _db.functions.invoke('converse', body: body);
      return (res.data as Map).cast<String, dynamic>();
    } on FunctionException catch (e) {
      final details = e.details;
      final message = details is Map && details['error'] is String
          ? details['error'] as String
          : 'Could not reach the tutor (${e.status}).';
      throw ConversationException(message);
    }
  }

  List<ChatMessage> _messages(Map<String, dynamic> data) => [
        for (final m in data['messages'] as List)
          ChatMessage.fromJson((m as Map).cast<String, dynamic>()),
      ];
}

final conversationRepositoryProvider =
    Provider((ref) => ConversationRepository(ref.watch(supabaseProvider)));
