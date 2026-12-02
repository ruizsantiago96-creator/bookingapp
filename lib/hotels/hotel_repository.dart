import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'hotel.dart';

abstract class HotelRepository {
  Future<void> addHotel(Hotel hotel);
  Stream<List<Hotel>> watchHotels();
  Future<String> bookStay(Hotel hotel, StayDates dates);
}

class StayDates {
  StayDates(DateTime checkIn, DateTime checkOut)
    : startDay = _calendarDay(checkIn),
      endDay = _calendarDay(checkOut) {
    if (nightCount < 1 || nightCount > maxNights) {
      throw ArgumentError('Invalid stay length');
    }
  }

  static const maxNights = 7;
  final int startDay;
  final int endDay;

  int get nightCount => endDay - startDay;

  static int _calendarDay(DateTime date) =>
      DateTime.utc(date.year, date.month, date.day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;
}

class StayUnavailable implements Exception {
  const StayUnavailable();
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
              id: document.id,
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

  @override
  Future<String> bookStay(Hotel hotel, StayDates dates) async {
    final user = FirebaseAuth.instance.currentUser;
    final hotelId = hotel.id;
    if (user == null || hotelId == null) {
      throw StateError('Booking requires a signed-in guest and a saved hotel');
    }

    final hotelRef = _hotels.doc(hotelId);
    final booking = hotelRef.collection('bookings').doc();
    final nights = [
      for (var day = dates.startDay; day < dates.endDay; day++)
        hotelRef.collection('reservedNights').doc(day.toString()),
    ];

    await FirebaseFirestore.instance.runTransaction<void>((transaction) async {
      for (final night in nights) {
        if ((await transaction.get(night)).exists) {
          throw const StayUnavailable();
        }
      }

      transaction.set(booking, {
        'guestId': user.uid,
        'startDay': dates.startDay,
        'endDay': dates.endDay,
        'nightlyRate': hotel.nightlyRate,
        'createdAt': FieldValue.serverTimestamp(),
      });
      for (var index = 0; index < nights.length; index++) {
        transaction.set(nights[index], {
          'bookingId': booking.id,
          'day': dates.startDay + index,
        });
      }
    });
    return booking.id;
  }
}
