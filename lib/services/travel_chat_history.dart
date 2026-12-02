import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

typedef TravelChatTurn = ({String question, String answer});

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
