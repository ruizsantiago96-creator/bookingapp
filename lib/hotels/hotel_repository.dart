import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'hotel.dart';

abstract class HotelRepository {
  Future<void> addHotel(Hotel hotel);
  Stream<List<Hotel>> watchHotels();
  Future<String> bookStay(Hotel hotel, StayDates dates);
  Stream<AccountRole?> watchRole();
  Future<void> setRole(AccountRole role);
  Stream<List<Hotel>> watchOwnedHotels();
  Stream<List<HotelBooking>> watchHotelBookings(Hotel hotel);
}

enum AccountRole { guest, owner }

class HotelBooking {
  const HotelBooking({
    required this.id,
    required this.startDay,
    required this.endDay,
    required this.nightlyRate,
  });

  final String id;
  final int startDay;
  final int endDay;
  final int nightlyRate;

  DateTime get checkIn => DateTime.utc(1970, 1, 1 + startDay);
  DateTime get checkOut => DateTime.utc(1970, 1, 1 + endDay);
  int get total => (endDay - startDay) * nightlyRate;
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

  String get _userId {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('No active session');
    return user.uid;
  }

  DocumentReference<Map<String, dynamic>> get _profile =>
      FirebaseFirestore.instance.collection('profiles').doc(_userId);

  @override
  Stream<AccountRole?> watchRole() => _profile.snapshots().map(
    (snapshot) => switch (snapshot.data()?['role']) {
      'guest' => AccountRole.guest,
      'owner' => AccountRole.owner,
      _ => null,
    },
  );

  @override
  Future<void> setRole(AccountRole role) => _profile.set({'role': role.name});

  @override
  Stream<List<Hotel>> watchHotels() => _watchHotels(_hotels.orderBy('name'));

  @override
  Stream<List<Hotel>> watchOwnedHotels() =>
      _watchHotels(_hotels.where('ownerId', isEqualTo: _userId));

  Stream<List<Hotel>> _watchHotels(Query<Map<String, dynamic>> query) =>
      query.snapshots().map(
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

  @override
  Stream<List<HotelBooking>> watchHotelBookings(Hotel hotel) {
    final hotelId = hotel.id;
    if (hotelId == null) throw ArgumentError('Expected a saved hotel');

    return _hotels
        .doc(hotelId)
        .collection('bookings')
        .orderBy('startDay')
        .snapshots()
        .map(
          (snapshot) => [
            for (final document in snapshot.docs)
              HotelBooking(
                id: document.id,
                startDay: document.data()['startDay'] as int,
                endDay: document.data()['endDay'] as int,
                nightlyRate: document.data()['nightlyRate'] as int,
              ),
          ],
        );
  }

  @override
  Future<void> addHotel(Hotel hotel) async {
    await _hotels.add({
      'ownerId': _userId,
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
