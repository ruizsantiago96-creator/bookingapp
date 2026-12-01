import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'hotel.dart';

abstract class HotelRepository {
  Future<void> addHotel(Hotel hotel);
  Stream<List<Hotel>> watchHotels();
}

class FirestoreHotelRepository implements HotelRepository {
  CollectionReference<Map<String, dynamic>> get _hotels =>
      FirebaseFirestore.instance.collection('hotels');

  @override
  Stream<List<Hotel>> watchHotels() {
    return _hotels
        .orderBy('name')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs.map((document) {
            final data = document.data();
            return Hotel(
              name: data['name'] as String,
              location: data['location'] as String,
              description: data['description'] as String,
              nightlyRate: data['nightlyRate'] as int,
            );
          }).toList(),
        );
  }

  @override
  Future<void> addHotel(Hotel hotel) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('No active session');

    await _hotels.add({
      'ownerId': user.uid,
      'name': hotel.name,
      'location': hotel.location,
      'description': hotel.description,
      'nightlyRate': hotel.nightlyRate,
    });
  }
}
