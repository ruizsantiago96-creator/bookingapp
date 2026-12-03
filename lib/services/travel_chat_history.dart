import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

typedef TravelChatTurn = ({String question, String answer});

typedef TravelChatSession = ({
  String title,
  DateTime? updatedAt,
  List<TravelChatTurn> turns,
});

// Persistencia y agrupación por sesiones del historial del asistente IA en Firestore.
class TravelChatHistory {
  TravelChatHistory() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('No active session');
    _turns = FirebaseFirestore.instance
        .collection('profiles')
        .doc(user.uid)
        .collection('travelChat');
  }

  late final CollectionReference<Map<String, dynamic>> _turns;

  Future<List<TravelChatTurn>> load() async {
    final result = await _turns
        .orderBy('createdAt', descending: true)
        .limit(50)
        .get();
    return [
      for (final doc in result.docs.reversed)
        if (doc.data() case {
          'question': final String question,
          'answer': final String answer,
        })
          (question: question, answer: answer),
    ];
  }

  Future<List<TravelChatSession>> loadSessions() async {
    final result = await _turns
        .orderBy('createdAt', descending: true)
        .limit(60)
        .get();

    final entries = <({TravelChatTurn turn, DateTime? at})>[];
    for (final doc in result.docs.reversed) {
      final data = doc.data();
      final question = data['question'];
      final answer = data['answer'];
      if (question is! String || answer is! String) continue;
      final createdAt = data['createdAt'];
      final at = createdAt is Timestamp ? createdAt.toDate() : null;
      entries.add((turn: (question: question, answer: answer), at: at));
    }

    if (entries.isEmpty) return const <TravelChatSession>[];

    const sessionGap = Duration(minutes: 20);
    final sessions = <TravelChatSession>[];
    var currentTurns = <TravelChatTurn>[];
    DateTime? lastAt;

    void flush() {
      if (currentTurns.isEmpty) return;
      sessions.add((
        title: currentTurns.first.question,
        updatedAt: lastAt,
        turns: List<TravelChatTurn>.unmodifiable(currentTurns),
      ));
      currentTurns = <TravelChatTurn>[];
    }

    for (final entry in entries) {
      if (currentTurns.isNotEmpty &&
          lastAt != null &&
          entry.at != null &&
          entry.at!.difference(lastAt) > sessionGap) {
        flush();
      }
      currentTurns.add(entry.turn);
      lastAt = entry.at ?? lastAt;
    }
    flush();

    return sessions.reversed.toList(growable: false);
  }

  String newTurnId() => _turns.doc().id;

  Future<void> save(String id, TravelChatTurn turn) async {
    final entry = _turns.doc(id);
    await FirebaseFirestore.instance.runTransaction<void>((transaction) async {
      final existing = await transaction.get(entry);
      if (existing.exists) return;
      transaction.set(entry, {
        'question': turn.question,
        'answer': turn.answer,
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }
}
