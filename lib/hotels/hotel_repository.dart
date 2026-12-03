import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../wallet/wallet_models.dart';
import 'hotel.dart';

// Contrato del Patrón Repositorio: define todas las operaciones de datos de hoteles,
// reservas, favoritos y perfil sin importar si vienen de Firestore o de un mock de prueba.
abstract class HotelRepository {
  Future<void> addHotel(Hotel hotel);
  Future<void> updateHotel(Hotel hotel);
  Future<void> deleteHotel(String hotelId);
  Stream<List<Hotel>> watchHotels();
  Future<String> bookStay(
    Hotel hotel,
    StayDates dates, {
    int guests = 1,
    SavedCard? paymentCard,
  });
  Future<void> cancelBooking(HotelBooking booking);
  Stream<Set<int>> watchUnavailableDays(Hotel hotel);
  Stream<List<HotelBooking>> watchGuestBookings();
  Stream<Set<String>> watchFavoriteIds();
  Future<void> toggleFavorite(String hotelId);
  Stream<String?> watchProfilePhoto();
  Future<void> setProfilePhoto(String? dataUrl);
  Stream<WalletState> watchWallet();
  Future<void> topUpWallet(int amount, {SavedCard? card});
  Future<void> addSavedCard(SavedCard card);
  Future<void> removeSavedCard(String cardId);
  Future<int> redeemCoupon(String code);
  Future<void> withdrawHostEarnings(int amount, String clabe);
  Stream<AccountRole> watchRole();
  Future<void> setRole(AccountRole role);
  Stream<List<Hotel>> watchOwnedHotels();
  Stream<List<HotelBooking>> watchHotelBookings(Hotel hotel);
}

// Rol activo del usuario dentro de la app: huésped (guest) o anfitrión (owner).
enum AccountRole { guest, owner }

// Modelo de una reserva confirmada o cancelada (con fechas, huéspedes, tarifas y proveedor de pago).
class HotelBooking {
  const HotelBooking({
    required this.id,
    this.hotelId = '',
    this.hotelName = '',
    this.hotelLocation = '',
    this.imageUrl,
    this.propertyType = PropertyType.hotel,
    this.guestName = 'Viajero',
    this.guestsCount = 1,
    required this.startDay,
    required this.endDay,
    required this.nightlyRate,
    this.cleaningFee = 0,
    this.serviceFee = 0,
    this.status = 'confirmed',
    this.paymentProvider,
  });

  final String id;
  final String hotelId;
  final String hotelName;
  final String hotelLocation;
  final String? imageUrl;
  final PropertyType propertyType;
  final String guestName;
  final int guestsCount;
  final int startDay;
  final int endDay;
  final int nightlyRate;
  final int cleaningFee;
  final int serviceFee;
  final String status;

  DateTime get checkIn => DateTime.utc(1970, 1, 1 + startDay);
  DateTime get checkOut => DateTime.utc(1970, 1, 1 + endDay);
  int get nightCount => endDay - startDay;
  int get subtotal => nightCount * nightlyRate;
  int get total => subtotal + cleaningFee + serviceFee;
  bool get isCancelled => status == 'cancelled';
  final String? paymentProvider;
}

// Rango de fechas de una estancia representado como días enteros UTC desde 1970 (máximo 14 noches).
class StayDates {
  StayDates(DateTime checkIn, DateTime checkOut)
    : startDay = calendarDay(checkIn),
      endDay = calendarDay(checkOut) {
    if (nightCount < 1 || nightCount > maxNights) {
      throw ArgumentError('Invalid stay length');
    }
  }

  static const maxNights = 14;
  final int startDay;
  final int endDay;

  int get nightCount => endDay - startDay;

  static int calendarDay(DateTime date) =>
      DateTime.utc(date.year, date.month, date.day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;
}

// Excepción que se lanza cuando alguien intenta reservar fechas ya ocupadas.
class StayUnavailable implements Exception {
  const StayUnavailable();
}

// Implementación real de HotelRepository conectada a Cloud Firestore en tiempo real.
class FirestoreHotelRepository implements HotelRepository {
  static bool _legacyRulesDetected = false;
  static final Set<String> _sessionFavorites = <String>{};
  static final Map<String, List<HotelBooking>> _sessionTrips = {};
  static final Map<String, String?> _sessionProfilePhotos = <String, String?>{};
  static final Map<String, Hotel> _sessionHotelExtras = <String, Hotel>{};
  static final Map<String, int> _sessionHotelCreatedAt = <String, int>{};
  static final Map<String, WalletState> _sessionWallets =
      <String, WalletState>{};
  final StreamController<Set<String>> _localFavCtrl =
      StreamController<Set<String>>.broadcast();
  final StreamController<List<HotelBooking>> _localTripsCtrl =
      StreamController<List<HotelBooking>>.broadcast();
  final StreamController<void> _localPhotoCtrl =
      StreamController<void>.broadcast();
  final StreamController<void> _localWalletCtrl =
      StreamController<void>.broadcast();

  CollectionReference<Map<String, dynamic>> get _hotels =>
      FirebaseFirestore.instance.collection('hotels');

  CollectionReference<Map<String, dynamic>> get _rootBookings =>
      FirebaseFirestore.instance.collection('bookings');

  User? get _currentUser => FirebaseAuth.instance.currentUser;

  String get _userId {
    final user = _currentUser;
    if (user == null) throw StateError('No active session');
    return user.uid;
  }

  static final Set<String> _ensuredProfileUids = <String>{};

  DocumentReference<Map<String, dynamic>> _profileFor(String uid) =>
      FirebaseFirestore.instance.collection('profiles').doc(uid);

  // Crea o actualiza automáticamente el documento profiles/{uid} al iniciar sesión.
  Future<void> _ensureProfile(User user) async {
    if (!_ensuredProfileUids.add(user.uid)) return;
    try {
      final docRef = _profileFor(user.uid);
      final snap = await docRef.get();
      final data = snap.data();
      final email = (user.email ?? '').trim();
      final name = (user.displayName ?? '').trim();
      final needsWrite =
          !snap.exists ||
          (email.isNotEmpty && data?['email'] != email) ||
          (name.isNotEmpty && data?['displayName'] != name);
      if (!needsWrite) return;
      await docRef.set({
        if (!snap.exists) 'role': AccountRole.guest.name,
        if (email.isNotEmpty) 'email': email,
        if (name.isNotEmpty) 'displayName': name,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {
      _ensuredProfileUids.remove(user.uid);
    }
  }

  @override
  Stream<AccountRole> watchRole() {
    return FirebaseAuth.instance.authStateChanges().asyncExpand((user) {
      if (user == null) {
        return Stream<AccountRole>.value(AccountRole.guest);
      }
      unawaited(_ensureProfile(user));
      return _profileFor(user.uid).snapshots().map(
        (snapshot) => switch (snapshot.data()?['role']) {
          'owner' => AccountRole.owner,
          _ => AccountRole.guest,
        },
      );
    });
  }

  @override
  Future<void> setRole(AccountRole role) =>
      _profileFor(_userId).set({'role': role.name}, SetOptions(merge: true));

  Stream<T> _watchForUser<T>({
    required T fallback,
    required Stream<T> Function(User user) connect,
  }) {
    return Stream<T>.multi((controller) {
      StreamSubscription<T>? innerSub;
      final authSub = FirebaseAuth.instance.authStateChanges().listen(
        (user) {
          unawaited(innerSub?.cancel());
          innerSub = null;
          if (user == null) {
            if (!controller.isClosed) controller.add(fallback);
            return;
          }
          innerSub = connect(user).listen(
            (value) {
              if (!controller.isClosed) controller.add(value);
            },
            onError: (Object err, StackTrace st) {
              if (!controller.isClosed) controller.addError(err, st);
            },
          );
        },
        onError: (Object err, StackTrace st) {
          if (!controller.isClosed) controller.addError(err, st);
        },
      );
      controller.onCancel = () async {
        await innerSub?.cancel();
        await authSub.cancel();
      };
    });
  }

  @override
  Stream<String?> watchProfilePhoto() {
    return _watchForUser<String?>(
      fallback: null,
      connect: (user) => Stream<String?>.multi((controller) {
        String? cloudPhoto;

        void emitCurrent() {
          if (!controller.isClosed) {
            final hasLocal = _sessionProfilePhotos.containsKey(user.uid);
            controller.add(
              hasLocal ? _sessionProfilePhotos[user.uid] : cloudPhoto,
            );
          }
        }

        final cloudSub = _profileFor(user.uid).snapshots().listen(
          (snap) {
            cloudPhoto = snap.data()?['photoData'] as String?;
            emitCurrent();
          },
          onError: (_) => emitCurrent(),
        );
        final localSub = _localPhotoCtrl.stream.listen((_) => emitCurrent());
        emitCurrent();

        controller.onCancel = () async {
          await cloudSub.cancel();
          await localSub.cancel();
        };
      }),
    );
  }

  @override
  Future<void> setProfilePhoto(String? dataUrl) async {
    final uid = _userId;
    _sessionProfilePhotos[uid] = dataUrl;
    _localPhotoCtrl.add(null);
    if (_legacyRulesDetected) return;
    try {
      await _profileFor(uid).set(
        {'photoData': dataUrl},
        SetOptions(merge: true),
      );
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        _legacyRulesDetected = true;
        return;
      }
      rethrow;
    }
  }

  WalletState _walletFromMap(Map<String, dynamic>? data) {
    if (data == null) return const WalletState();
    final rawCards = data['savedCards'];
    final rawCoupons = data['redeemedCoupons'];
    final rawTx = data['walletTransactions'];
    return WalletState(
      balance: (data['walletBalance'] as num?)?.toInt() ?? 0,
      withdrawnTotal: (data['walletWithdrawn'] as num?)?.toInt() ?? 0,
      cards: [
        if (rawCards is Iterable)
          for (final c in rawCards)
            if (c is Map<String, dynamic>) SavedCard.fromMap(c),
      ],
      redeemedCoupons: {
        if (rawCoupons is Iterable) ...rawCoupons.whereType<String>(),
      },
      transactions: [
        if (rawTx is Iterable)
          for (final t in rawTx)
            if (t is Map<String, dynamic>) WalletTransaction.fromMap(t),
      ],
    );
  }

  Future<WalletState> _currentWalletFor(String uid) async {
    if (_sessionWallets.containsKey(uid)) {
      return _sessionWallets[uid]!;
    }
    try {
      final snap = await _profileFor(uid).get();
      final parsed = _walletFromMap(snap.data());
      if (snap.data()?.containsKey('walletBalance') == true ||
          snap.data()?.containsKey('savedCards') == true) {
        _sessionWallets[uid] = parsed;
      }
      return parsed;
    } catch (_) {
      return const WalletState();
    }
  }

  Future<void> _saveWallet(String uid, WalletState next) async {
    final trimmedTx = next.transactions.length > 30
        ? next.transactions.sublist(0, 30)
        : next.transactions;
    final cleanState = next.copyWith(transactions: trimmedTx);
    _sessionWallets[uid] = cleanState;
    _localWalletCtrl.add(null);
    try {
      await _profileFor(uid).set({
        'walletBalance': cleanState.balance,
        'walletWithdrawn': cleanState.withdrawnTotal,
        'savedCards': [for (final c in cleanState.cards) c.toMap()],
        'redeemedCoupons': cleanState.redeemedCoupons.toList(),
        'walletTransactions': [
          for (final t in cleanState.transactions) t.toMap(),
        ],
      }, SetOptions(merge: true));
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        _legacyRulesDetected = true;
        return;
      }
      rethrow;
    }
  }

  @override
  Stream<WalletState> watchWallet() {
    return _watchForUser<WalletState>(
      fallback: const WalletState(),
      connect: (user) => Stream<WalletState>.multi((controller) {
        WalletState cloudWallet = const WalletState();

        void emitCurrent() {
          if (!controller.isClosed) {
            controller.add(_sessionWallets[user.uid] ?? cloudWallet);
          }
        }

        final cloudSub = _profileFor(user.uid).snapshots().listen(
          (snap) {
            final data = snap.data();
            if (data != null &&
                (data.containsKey('walletBalance') ||
                    data.containsKey('savedCards'))) {
              cloudWallet = _walletFromMap(data);
              _sessionWallets[user.uid] = cloudWallet;
            }
            emitCurrent();
          },
          onError: (_) => emitCurrent(),
        );
        final localSub = _localWalletCtrl.stream.listen((_) => emitCurrent());
        emitCurrent();

        controller.onCancel = () async {
          await cloudSub.cancel();
          await localSub.cancel();
        };
      }),
    );
  }

  @override
  Future<void> topUpWallet(int amount, {SavedCard? card}) async {
    if (amount <= 0) throw const WalletException('Ingresa un monto válido.');
    final uid = _userId;
    final label = card != null
        ? 'Recarga con ${card.brand} •••• ${card.last4}'
        : 'Recarga de saldo';
    final now = DateTime.now().millisecondsSinceEpoch;
    final profile = _profileFor(uid);
    final tx = WalletTransaction(
      id: profile.parent.doc().id,
      type: 'topup',
      title: label,
      amount: amount,
      timestampMs: now,
    );
    try {
      final saved = await FirebaseFirestore.instance.runTransaction<WalletState>(
        (transaction) async {
          final snapshot = await transaction.get(profile);
          final current = _walletFromMap(snapshot.data());
          final next = current.copyWith(
            balance: current.balance + amount,
            transactions: [tx, ...current.transactions.take(29)],
          );
          transaction.set(profile, {
            'walletBalance': next.balance,
            'walletTransactions': [
              for (final movement in next.transactions) movement.toMap(),
            ],
          }, SetOptions(merge: true));
          return next;
        },
      );
      _sessionWallets[uid] = saved;
      _localWalletCtrl.add(null);
    } on FirebaseException {
      throw const WalletException('No se pudo guardar la recarga. Intenta de nuevo.');
    }
  }

  @override
  Future<void> addSavedCard(SavedCard card) async {
    final uid = _userId;
    final current = await _currentWalletFor(uid);
    await _saveWallet(uid, current.copyWith(cards: [...current.cards, card]));
  }

  @override
  Future<void> removeSavedCard(String cardId) async {
    final uid = _userId;
    final current = await _currentWalletFor(uid);
    await _saveWallet(
      uid,
      current.copyWith(
        cards: [
          for (final c in current.cards)
            if (c.id != cardId) c,
        ],
      ),
    );
  }

  @override
  Future<int> redeemCoupon(String code) async {
    final normalized = code.trim().toUpperCase();
    final entry = AvailableCoupons.catalog[normalized];
    if (entry == null) {
      throw const WalletException('Ese código promocional no existe o expiró.');
    }
    final uid = _userId;
    final current = await _currentWalletFor(uid);
    if (current.redeemedCoupons.contains(normalized)) {
      throw const WalletException('Ya canjeaste este cupón anteriormente.');
    }
    final bonus = entry.$1;
    final now = DateTime.now().millisecondsSinceEpoch;
    final tx = WalletTransaction(
      id: 'cpn-$now',
      type: 'coupon',
      title: 'Cupón $normalized · ${entry.$2}',
      amount: bonus,
      timestampMs: now,
    );
    await _saveWallet(
      uid,
      current.copyWith(
        balance: current.balance + bonus,
        redeemedCoupons: {...current.redeemedCoupons, normalized},
        transactions: [tx, ...current.transactions],
      ),
    );
    return bonus;
  }

  @override
  Future<void> withdrawHostEarnings(int amount, String clabe) async {
    if (amount <= 0) {
      throw const WalletException('No tienes ganancias disponibles para retirar.');
    }
    final uid = _userId;
    final current = await _currentWalletFor(uid);
    final tail = clabe.length >= 4 ? clabe.substring(clabe.length - 4) : clabe;
    final now = DateTime.now().millisecondsSinceEpoch;
    final tx = WalletTransaction(
      id: 'wd-$now',
      type: 'withdrawal',
      title: 'Retiro a cuenta CLABE •••• $tail',
      amount: -amount,
      timestampMs: now,
    );
    await _saveWallet(
      uid,
      current.copyWith(
        withdrawnTotal: current.withdrawnTotal + amount,
        transactions: [tx, ...current.transactions],
      ),
    );
  }

  @override
  Stream<Set<String>> watchFavoriteIds() {
    return _watchForUser<Set<String>>(
      fallback: const <String>{},
      connect: (user) => Stream<Set<String>>.multi((controller) {
        Set<String> cloudFavs = const <String>{};

        void emitMerged() {
          if (!controller.isClosed) {
            controller.add({...cloudFavs, ..._sessionFavorites});
          }
        }

        final cloudSub = _profileFor(user.uid).snapshots().listen(
          (snapshot) {
            final raw = snapshot.data()?['favoriteIds'];
            if (raw is Iterable) {
              cloudFavs = raw.whereType<String>().toSet();
            } else {
              cloudFavs = const <String>{};
            }
            emitMerged();
          },
          onError: (_) => emitMerged(),
        );

        final localSub = _localFavCtrl.stream.listen((_) => emitMerged());
        emitMerged();

        controller.onCancel = () async {
          await cloudSub.cancel();
          await localSub.cancel();
        };
      }),
    );
  }

  @override
  Future<void> toggleFavorite(String hotelId) async {
    if (_sessionFavorites.contains(hotelId)) {
      _sessionFavorites.remove(hotelId);
    } else {
      _sessionFavorites.add(hotelId);
    }
    _localFavCtrl.add({..._sessionFavorites});
    if (_legacyRulesDetected) return;

    final profile = _profileFor(_userId);
    try {
      final snapshot = await profile.get();
      final current = <String>{
        if (snapshot.data()?['favoriteIds'] case final Iterable<dynamic> items)
          ...items.whereType<String>(),
      };
      if (_sessionFavorites.contains(hotelId)) {
        current.add(hotelId);
      } else {
        current.remove(hotelId);
      }
      await profile.set(
        {'favoriteIds': current.toList()},
        SetOptions(merge: true),
      );
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        _legacyRulesDetected = true;
        return;
      }
      rethrow;
    }
  }

  // Escucha el catálogo completo de hoteles en tiempo real, ordenados por creación más reciente.
  @override
  Stream<List<Hotel>> watchHotels() {
    return FirebaseAuth.instance.authStateChanges().asyncExpand(
      (_) => _watchHotels(_hotels.orderBy('name')),
    );
  }

  @override
  Stream<List<Hotel>> watchOwnedHotels() {
    return FirebaseAuth.instance.authStateChanges().asyncExpand((user) {
      if (user == null) return Stream<List<Hotel>>.value(const []);
      return _watchHotels(_hotels.where('ownerId', isEqualTo: user.uid));
    });
  }

  Stream<List<Hotel>> _watchHotels(Query<Map<String, dynamic>> query) =>
      query.snapshots().map((snapshot) {
        final items = <({Hotel hotel, int createdAtMs})>[
          for (final doc in snapshot.docs)
            (
              hotel: _hotelFromDoc(doc),
              createdAtMs: _createdAtMs(doc),
            ),
        ];
        items.sort((a, b) {
          final byTime = b.createdAtMs.compareTo(a.createdAtMs);
          if (byTime != 0) return byTime;
          return a.hotel.name.toLowerCase().compareTo(
            b.hotel.name.toLowerCase(),
          );
        });
        return [for (final item in items) item.hotel];
      });

  int _createdAtMs(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final ts = doc.data()['createdAt'];
    if (ts is Timestamp) return ts.millisecondsSinceEpoch;
    return _sessionHotelCreatedAt[doc.id] ?? 0;
  }

  Hotel _hotelFromDoc(QueryDocumentSnapshot<Map<String, dynamic>> document) {
    final data = document.data();
    final cached = _sessionHotelExtras[document.id];
    return Hotel(
      id: document.id,
      ownerId: data['ownerId'] as String?,
      hostName:
          (data['hostName'] as String?) ??
          cached?.hostName ??
          'Anfitrión verificado',
      name: (data['name'] as String?) ?? 'Alojamiento',
      location: (data['location'] as String?) ?? '',
      description: (data['description'] as String?) ?? '',
      nightlyRate: (data['nightlyRate'] as num?)?.toInt() ?? 1000,
      cleaningFee:
          (data['cleaningFee'] as num?)?.toInt() ?? cached?.cleaningFee ?? 0,
      propertyType: data['propertyType'] != null
          ? PropertyType.fromName(data['propertyType'] as String?)
          : (cached?.propertyType ?? PropertyType.hotel),
      maxGuests: (data['maxGuests'] as num?)?.toInt() ?? cached?.maxGuests ?? 2,
      bedrooms: (data['bedrooms'] as num?)?.toInt() ?? cached?.bedrooms ?? 1,
      beds: (data['beds'] as num?)?.toInt() ?? cached?.beds ?? 1,
      bathrooms: (data['bathrooms'] as num?)?.toInt() ?? cached?.bathrooms ?? 1,
      unitsAvailable:
          (data['unitsAvailable'] as num?)?.toInt() ??
          cached?.unitsAvailable ??
          1,
      amenities: [
        if (data['amenities'] case final Iterable<dynamic> list)
          ...list.whereType<String>()
        else if (cached != null)
          ...cached.amenities
        else
          ...const ['wifi', 'ac'],
      ],
      imageUrls: [
        if (data['imageUrls'] case final Iterable<dynamic> list)
          ...list.whereType<String>()
        else if (cached != null)
          ...cached.imageUrls,
      ],
      rating: (data['rating'] as num?)?.toDouble() ?? 4.85,
      reviewCount: (data['reviewCount'] as num?)?.toInt() ?? 12,
    );
  }

  Map<String, dynamic> _hotelToMap(Hotel hotel, {required String ownerId}) {
    final user = _currentUser;
    final hostLabel = user?.displayName?.trim().isNotEmpty == true
        ? user!.displayName!.trim()
        : hotel.hostName;
    return {
      'ownerId': ownerId,
      'hostName': hostLabel,
      ..._editableHotelFields(hotel),
      'rating': hotel.rating,
      'reviewCount': hotel.reviewCount,
      'createdAt': FieldValue.serverTimestamp(),
    };
  }

  Map<String, dynamic> _editableHotelFields(Hotel hotel) {
    return {
      'name': hotel.name,
      'location': hotel.location,
      'description': hotel.description,
      'nightlyRate': hotel.nightlyRate,
      'cleaningFee': hotel.cleaningFee,
      'propertyType': hotel.propertyType.name,
      'maxGuests': hotel.maxGuests,
      'bedrooms': hotel.bedrooms,
      'beds': hotel.beds,
      'bathrooms': hotel.bathrooms,
      'unitsAvailable': hotel.unitsAvailable < 1 ? 1 : hotel.unitsAvailable,
      'amenities': hotel.amenities,
      'imageUrls': hotel.imageUrls,
    };
  }

  // Publica un alojamiento nuevo en Firestore (con respaldo si las reglas aún son antiguas).
  @override
  Future<void> addHotel(Hotel hotel) async {
    final uid = _userId;
    if (_legacyRulesDetected) {
      final ref = await _hotels.add({
        'ownerId': uid,
        'name': hotel.name,
        'location': hotel.location,
        'description': hotel.description,
        'nightlyRate': hotel.nightlyRate,
      });
      _sessionHotelExtras[ref.id] = hotel.copyWith(id: ref.id, ownerId: uid);
      _sessionHotelCreatedAt[ref.id] = DateTime.now().millisecondsSinceEpoch;
      return;
    }
    try {
      await _hotels.add(_hotelToMap(hotel, ownerId: uid));
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        _legacyRulesDetected = true;
        final ref = await _hotels.add({
          'ownerId': uid,
          'name': hotel.name,
          'location': hotel.location,
          'description': hotel.description,
          'nightlyRate': hotel.nightlyRate,
        });
        _sessionHotelExtras[ref.id] = hotel.copyWith(id: ref.id, ownerId: uid);
        _sessionHotelCreatedAt[ref.id] = DateTime.now().millisecondsSinceEpoch;
      } else {
        rethrow;
      }
    }
  }

  @override
  Future<void> updateHotel(Hotel hotel) async {
    final id = hotel.id;
    if (id == null) throw ArgumentError('Expected a saved hotel');
    await _hotels.doc(id).update(_editableHotelFields(hotel));
    _sessionHotelExtras.remove(id);
  }

  @override
  Future<void> deleteHotel(String hotelId) async {
    await _hotels.doc(hotelId).delete();
  }

  @override
  Stream<Set<int>> watchUnavailableDays(Hotel hotel) {
    final hotelId = hotel.id;
    if (hotelId == null) {
      return Stream<Set<int>>.error(StateError('Expected a saved hotel'));
    }
    final hotelRef = _hotels.doc(hotelId);
    return Stream.multi((controller) {
      int? capacity;
      Map<int, int>? bookedByDay;

      void emitAvailability() {
        final units = capacity;
        final booked = bookedByDay;
        if (units != null && booked != null) {
          controller.add({
            for (final entry in booked.entries)
              if (entry.value >= units) entry.key,
          });
        }
      }

      final hotelSubscription = hotelRef
          .snapshots(includeMetadataChanges: true)
          .listen((snapshot) {
            if (snapshot.metadata.isFromCache) {
              if (capacity != null) {
                capacity = null;
                controller.addError(StateError('Hotel availability is offline'));
              }
              return;
            }
            final data = snapshot.data();
            if (data == null) {
              capacity = null;
              controller.addError(const StayUnavailable());
              return;
            }
            capacity = _availableUnits(data);
            emitAvailability();
          }, onError: (Object error, StackTrace stackTrace) {
            capacity = null;
            controller.addError(error, stackTrace);
          });
      final nightsSubscription = hotelRef
          .collection('reservedNights')
          .snapshots(includeMetadataChanges: true)
          .listen((snapshot) {
            if (snapshot.metadata.isFromCache) {
              if (bookedByDay != null) {
                bookedByDay = null;
                controller.addError(StateError('Night availability is offline'));
              }
              return;
            }
            final booked = <int, int>{};
            for (final doc in snapshot.docs) {
              final data = doc.data();
              final day = (data['day'] as num?)?.toInt() ?? int.tryParse(doc.id);
              if (day != null) booked[day] = _bookedUnits(data);
            }
            bookedByDay = booked;
            emitAvailability();
          }, onError: (Object error, StackTrace stackTrace) {
            bookedByDay = null;
            controller.addError(error, stackTrace);
          });
      controller.onCancel = () async {
        await Future.wait([
          hotelSubscription.cancel(),
          nightsSubscription.cancel(),
        ]);
      };
    });
  }

  int _availableUnits(Map<String, dynamic> hotel) {
    final units = (hotel['unitsAvailable'] as num?)?.toInt() ?? 1;
    return units < 1 ? 1 : units;
  }

  int _bookedUnits(Map<String, dynamic>? night) =>
      night == null ? 0 : (night['bookedUnits'] as num?)?.toInt() ?? 1;

  HotelBooking _bookingFromDoc(
    String id,
    Map<String, dynamic> data, {
    Hotel? fallbackHotel,
  }) {
    return HotelBooking(
      id: id,
      hotelId: (data['hotelId'] as String?) ?? fallbackHotel?.id ?? '',
      hotelName: (data['hotelName'] as String?) ?? fallbackHotel?.name ?? '',
      hotelLocation:
          (data['hotelLocation'] as String?) ?? fallbackHotel?.location ?? '',
      imageUrl:
          (data['imageUrl'] as String?) ??
          (fallbackHotel?.imageUrls.isNotEmpty == true
              ? fallbackHotel!.imageUrls.first
              : null),
      propertyType: PropertyType.fromName(
        (data['propertyType'] as String?) ?? fallbackHotel?.propertyType.name,
      ),
      guestName: (data['guestName'] as String?) ?? 'Viajero',
      guestsCount: (data['guestsCount'] as num?)?.toInt() ?? 1,
      startDay: (data['startDay'] as num).toInt(),
      endDay: (data['endDay'] as num).toInt(),
      nightlyRate: (data['nightlyRate'] as num).toInt(),
      cleaningFee: (data['cleaningFee'] as num?)?.toInt() ?? 0,
      serviceFee: (data['serviceFee'] as num?)?.toInt() ?? 0,
      status: (data['status'] as String?) ?? 'confirmed',
      paymentProvider: data['paymentProvider'] as String?,
    );
  }

  // Escucha en tiempo real las reservas recibidas por un alojamiento específico.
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
              _bookingFromDoc(
                document.id,
                document.data(),
                fallbackHotel: hotel,
              ),
          ],
        );
  }

  @override
  Stream<List<HotelBooking>> watchGuestBookings() {
    return _watchForUser<List<HotelBooking>>(
      fallback: const <HotelBooking>[],
      connect: (user) => Stream<List<HotelBooking>>.multi((controller) {
        List<HotelBooking> cloudTrips = const <HotelBooking>[];

        void emitMerged() {
          if (controller.isClosed) return;
          final byId = <String, HotelBooking>{
            for (final t in _sessionTrips[user.uid] ?? const <HotelBooking>[])
              t.id: t,
            for (final t in cloudTrips) t.id: t,
          };
          final list = byId.values.toList()
            ..sort((a, b) => b.startDay.compareTo(a.startDay));
          controller.add(list);
        }

        final cloudSub = _profileFor(user.uid).collection('trips').snapshots().listen(
          (snap) {
            cloudTrips = [
              for (final doc in snap.docs) _bookingFromDoc(doc.id, doc.data()),
            ];
            emitMerged();
          },
          onError: controller.addError,
        );
        final localSub = _localTripsCtrl.stream.listen((_) => emitMerged());
        emitMerged();

        controller.onCancel = () async {
          await cloudSub.cancel();
          await localSub.cancel();
        };
      }),
    );
  }

  @override
  Future<String> bookStay(
    Hotel hotel,
    StayDates dates, {
    int guests = 1,
    SavedCard? paymentCard,
  }) async {
    final user = _currentUser;
    final hotelId = hotel.id;
    if (user == null || hotelId == null) {
      throw StateError('Booking requires a signed-in guest and a saved hotel');
    }

    final subtotal = dates.nightCount * hotel.nightlyRate;
    final serviceFee = (subtotal * 0.08).round();
    final totalCost = subtotal + hotel.cleaningFee + serviceFee;

    final hotelRef = _hotels.doc(hotelId);
    final bookingRef = hotelRef.collection('bookings').doc();
    final rootBookingRef = _rootBookings.doc(bookingRef.id);
    final profile = _profileFor(user.uid);
    final guestTripRef = profile.collection('trips').doc(bookingRef.id);
    final nights = [
      for (var day = dates.startDay; day < dates.endDay; day++)
        hotelRef.collection('reservedNights').doc(day.toString()),
    ];

    final guestLabel = user.displayName?.trim().isNotEmpty == true
        ? user.displayName!.trim()
        : (user.email ?? 'Viajero');

    final payload = <String, dynamic>{
      'guestId': user.uid,
      if (hotel.ownerId != null) 'ownerId': hotel.ownerId,
      'guestName': guestLabel,
      'guestsCount': guests,
      'hotelId': hotelId,
      'hotelName': hotel.name,
      'hotelLocation': hotel.location,
      'imageUrl': hotel.imageUrls.isNotEmpty ? hotel.imageUrls.first : null,
      'propertyType': hotel.propertyType.name,
      'startDay': dates.startDay,
      'endDay': dates.endDay,
      'nightlyRate': hotel.nightlyRate,
      'cleaningFee': hotel.cleaningFee,
      'serviceFee': serviceFee,
      'status': 'confirmed',
      'createdAt': FieldValue.serverTimestamp(),
    };

    final payment = WalletTransaction(
      id: 'pay-${bookingRef.id}',
      type: 'payment',
      title: paymentCard == null
          ? 'Estancia · ${hotel.name}'
          : 'Pago ${paymentCard.brand} •••• ${paymentCard.last4} · ${hotel.name}',
      amount: -totalCost,
      timestampMs: DateTime.now().millisecondsSinceEpoch,
    );

    Future<Map<String, dynamic>> chargeFields(Transaction transaction) async {
      final snapshot = await transaction.get(profile);
      final wallet = _walletFromMap(snapshot.data());
      if (paymentCard == null && wallet.balance < totalCost) {
        throw InsufficientFundsException(
          available: wallet.balance,
          requiredTotal: totalCost,
        );
      }
      if (paymentCard != null &&
          !wallet.cards.any((card) => card.id == paymentCard.id)) {
        throw const WalletException('La tarjeta de prueba ya no está disponible.');
      }
      return {
        'walletBalance': paymentCard == null
            ? wallet.balance - totalCost
            : wallet.balance,
        'walletTransactions': [
          payment.toMap(),
          for (final entry in wallet.transactions.take(29)) entry.toMap(),
        ],
      };
    }

    Future<List<int>> readNightCounts(Transaction transaction) async {
      final currentHotel = (await transaction.get(hotelRef)).data();
      if (currentHotel == null) throw const StayUnavailable();
      final capacity = _availableUnits(currentHotel);
      final counts = <int>[];
      for (final night in nights) {
        final count = _bookedUnits((await transaction.get(night)).data());
        if (count >= capacity) throw const StayUnavailable();
        counts.add(count);
      }
      return counts;
    }

    void reserveNights(Transaction transaction, List<int> nightCounts) {
      for (var index = 0; index < nights.length; index++) {
        transaction.set(nights[index], {
          'bookingId': bookingRef.id,
          'day': dates.startDay + index,
          'bookedUnits': nightCounts[index] + 1,
        });
      }
    }

    try {
      await FirebaseFirestore.instance.runTransaction<void>((
        transaction,
      ) async {
        final nightCounts = await readNightCounts(transaction);
        final wallet = await chargeFields(transaction);

        transaction.set(bookingRef, payload);
        transaction.set(rootBookingRef, payload);
        transaction.set(guestTripRef, payload);
        transaction.set(profile, wallet, SetOptions(merge: true));

        reserveNights(transaction, nightCounts);
      });
    } on FirebaseException catch (e) {
      if (e.code != 'permission-denied') rethrow;
      // Respaldo compatible con las reglas anteriores de Firebase si aún no se han desplegado
      await FirebaseFirestore.instance.runTransaction<void>((
        transaction,
      ) async {
        final nightCounts = await readNightCounts(transaction);
        final wallet = await chargeFields(transaction);
        transaction.set(bookingRef, {
          'guestId': user.uid,
          'startDay': dates.startDay,
          'endDay': dates.endDay,
          'nightlyRate': hotel.nightlyRate,
          'createdAt': FieldValue.serverTimestamp(),
        });
        transaction.set(guestTripRef, payload);
        transaction.set(profile, wallet, SetOptions(merge: true));
        reserveNights(transaction, nightCounts);
      });
    }

    final sessionTrips = _sessionTrips.putIfAbsent(user.uid, () => []);
    sessionTrips.insert(
      0,
      HotelBooking(
        id: bookingRef.id,
        hotelId: hotelId,
        hotelName: hotel.name,
        hotelLocation: hotel.location,
        imageUrl: hotel.imageUrls.isNotEmpty ? hotel.imageUrls.first : null,
        propertyType: hotel.propertyType,
        guestName: guestLabel,
        guestsCount: guests,
        startDay: dates.startDay,
        endDay: dates.endDay,
        nightlyRate: hotel.nightlyRate,
        cleaningFee: hotel.cleaningFee,
        serviceFee: serviceFee,
      ),
    );
    _localTripsCtrl.add(List.unmodifiable(sessionTrips));

    return bookingRef.id;
  }

  @override
  Future<void> cancelBooking(HotelBooking booking) async {
    final user = _currentUser;
    if (user == null || booking.hotelId.isEmpty || booking.isCancelled) return;

    final hotelRef = _hotels.doc(booking.hotelId);
    final bookingRef = hotelRef.collection('bookings').doc(booking.id);
    final rootBookingRef = _rootBookings.doc(booking.id);
    final guestTripRef = _profileFor(user.uid)
        .collection('trips')
        .doc(booking.id);
    final nights = [
      for (var day = booking.startDay; day < booking.endDay; day++)
        hotelRef.collection('reservedNights').doc(day.toString()),
    ];

    final cancelled = await FirebaseFirestore.instance.runTransaction<bool>((
      transaction,
    ) async {
      final savedBooking = (await transaction.get(bookingRef)).data();
      if (savedBooking == null ||
          savedBooking['guestId'] != user.uid ||
          savedBooking['startDay'] != booking.startDay ||
          savedBooking['endDay'] != booking.endDay) {
        throw StateError('Booking no longer matches this stay');
      }
      if (savedBooking['status'] == 'cancelled') return false;
      if (savedBooking['paymentProvider'] == 'stripe') {
        throw StateError('Stripe bookings require the Stripe refund workflow');
      }
      final snapshots = [
        for (final night in nights) await transaction.get(night),
      ];
      transaction.update(bookingRef, {'status': 'cancelled'});
      transaction.update(guestTripRef, {'status': 'cancelled'});
      if (savedBooking['hotelId'] == booking.hotelId) {
        transaction.update(rootBookingRef, {'status': 'cancelled'});
      }

      for (var i = 0; i < nights.length; i++) {
        final snap = snapshots[i];
        if (!snap.exists) continue;
        final current = _bookedUnits(snap.data());
        if (current <= 1) {
          transaction.delete(nights[i]);
        } else {
          transaction.update(nights[i], {'bookedUnits': current - 1});
        }
      }
      return true;
    });
    if (!cancelled) return;

    final sessionTrips = _sessionTrips[user.uid] ?? [];
    for (var i = 0; i < sessionTrips.length; i++) {
      if (sessionTrips[i].id == booking.id) {
        final item = sessionTrips[i];
        sessionTrips[i] = HotelBooking(
          id: item.id,
          hotelId: item.hotelId,
          hotelName: item.hotelName,
          hotelLocation: item.hotelLocation,
          imageUrl: item.imageUrl,
          propertyType: item.propertyType,
          guestName: item.guestName,
          guestsCount: item.guestsCount,
          startDay: item.startDay,
          endDay: item.endDay,
          nightlyRate: item.nightlyRate,
          cleaningFee: item.cleaningFee,
          serviceFee: item.serviceFee,
          status: 'cancelled',
        );
      }
    }
    _localTripsCtrl.add(List.unmodifiable(sessionTrips));

    // Reembolso automático del total a la Billetera del viajero
    final currentWallet = await _currentWalletFor(user.uid);
    final now = DateTime.now().millisecondsSinceEpoch;
    final refundTx = WalletTransaction(
      id: 'ref-${booking.id}',
      type: 'refund',
      title:
          'Reembolso · ${booking.hotelName.isEmpty ? 'Reserva cancelada' : booking.hotelName}',
      amount: booking.total,
      timestampMs: now,
    );
    await _saveWallet(
      user.uid,
      currentWallet.copyWith(
        balance: currentWallet.balance + booking.total,
        transactions: [refundTx, ...currentWallet.transactions],
      ),
    );
  }
}
