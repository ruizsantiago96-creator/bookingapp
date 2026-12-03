import 'dart:async';

import 'package:bookingapp/auth/auth_gate.dart';
import 'package:bookingapp/auth/auth_service.dart';
import 'package:bookingapp/hotels/hotel.dart';
import 'package:bookingapp/hotels/hotel_repository.dart';
import 'package:bookingapp/pages/book_stay.dart';
import 'package:bookingapp/pages/home.dart';
import 'package:bookingapp/pages/hotel_detail.dart';
import 'package:bookingapp/pages/owner_hotels.dart';
import 'package:bookingapp/pages/sign_in.dart';
import 'package:bookingapp/pages/sign_up.dart';
import 'package:bookingapp/pages/wallet_page.dart';
import 'package:bookingapp/services/stripe_booking_sandbox.dart';
import 'package:bookingapp/theme/app_theme.dart';
import 'package:bookingapp/wallet/wallet_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeAuthService implements AuthService {
  FakeAuthService({AuthUser? initialUser}) : _user = initialUser;

  final _changes = StreamController<AuthUser?>.broadcast();
  AuthUser? _user;
  String? resetEmail;
  String? signInError;

  @override
  AuthUser? get currentUser => _user;

  @override
  Stream<AuthUser?> get userChanges async* {
    yield _user;
    yield* _changes.stream;
  }

  @override
  Future<void> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    _user = AuthUser(email: email, displayName: name);
    _changes.add(_user);
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    if (signInError != null) throw AuthFailure(signInError!);
    _user = AuthUser(email: email, displayName: 'Viajero');
    _changes.add(_user);
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    resetEmail = email;
  }

  @override
  Future<bool> signInWithGoogle() async {
    await signIn(email: 'google@example.com', password: '');
    return true;
  }

  @override
  Future<void> signOut() async {
    _user = null;
    _changes.add(null);
  }

  Future<void> dispose() => _changes.close();
}

class FakeHotelRepository implements HotelRepository {
  FakeHotelRepository({this.role = AccountRole.guest});

  AccountRole role;
  final _roleChanges = StreamController<AccountRole>.broadcast();
  final _favoriteChanges = StreamController<Set<String>>.broadcast();
  final _guestTripsChanges = StreamController<List<HotelBooking>>.broadcast();

  Set<String> favorites = <String>{};
  List<HotelBooking> guestTrips = <HotelBooking>[];
  Set<int> unavailableDays = <int>{};
  Stream<Set<int>>? availabilityUpdates;
  Hotel? savedHotel;
  Hotel? ownedHotel;
  bool failHotelUpdate = false;
  StayDates? bookedDates;
  int? bookedGuests;
  bool stayUnavailable = false;

  final List<Hotel> catalog = const [
    Hotel(
      id: 'hotel-centro',
      name: 'Hotel Centro',
      location: 'Puebla',
      description: 'Habitaciones cerca del centro histórico.',
      nightlyRate: 1200,
      propertyType: PropertyType.hotel,
      unitsAvailable: 5,
      maxGuests: 4,
    ),
    Hotel(
      id: 'casa-valle',
      name: 'Casa Valle',
      location: 'Valle de Bravo',
      description: 'Casa entera rodeada de bosque con chimenea.',
      nightlyRate: 2500,
      cleaningFee: 400,
      propertyType: PropertyType.house,
      unitsAvailable: 1,
      maxGuests: 6,
      bedrooms: 3,
      beds: 4,
      bathrooms: 2,
    ),
  ];

  @override
  Stream<AccountRole> watchRole() async* {
    yield role;
    yield* _roleChanges.stream;
  }

  @override
  Future<void> setRole(AccountRole role) async {
    this.role = role;
    _roleChanges.add(role);
  }

  @override
  Stream<Set<String>> watchFavoriteIds() async* {
    yield favorites;
    yield* _favoriteChanges.stream;
  }

  String? profilePhoto;
  final _photoChanges = StreamController<String?>.broadcast();

  @override
  Stream<String?> watchProfilePhoto() async* {
    yield profilePhoto;
    yield* _photoChanges.stream;
  }

  @override
  Future<void> setProfilePhoto(String? dataUrl) async {
    profilePhoto = dataUrl;
    _photoChanges.add(dataUrl);
  }

  WalletState wallet = const WalletState(balance: 5000);
  final _walletChanges = StreamController<WalletState>.broadcast();

  @override
  Stream<WalletState> watchWallet() async* {
    yield wallet;
    yield* _walletChanges.stream;
  }

  @override
  Future<void> topUpWallet(int amount, {SavedCard? card}) async {
    wallet = wallet.copyWith(balance: wallet.balance + amount);
    _walletChanges.add(wallet);
  }

  @override
  Future<void> addSavedCard(SavedCard card) async {
    wallet = wallet.copyWith(cards: [...wallet.cards, card]);
    _walletChanges.add(wallet);
  }

  @override
  Future<void> removeSavedCard(String cardId) async {
    wallet = wallet.copyWith(
      cards: [
        for (final c in wallet.cards)
          if (c.id != cardId) c,
      ],
    );
    _walletChanges.add(wallet);
  }

  @override
  Future<int> redeemCoupon(String code) async {
    final normalized = code.trim().toUpperCase();
    final bonus = AvailableCoupons.catalog[normalized]?.$1 ?? 0;
    if (bonus == 0) throw const WalletException('Código inválido');
    wallet = wallet.copyWith(
      balance: wallet.balance + bonus,
      redeemedCoupons: {...wallet.redeemedCoupons, normalized},
    );
    _walletChanges.add(wallet);
    return bonus;
  }

  @override
  Future<void> withdrawHostEarnings(int amount, String clabe) async {
    wallet = wallet.copyWith(withdrawnTotal: wallet.withdrawnTotal + amount);
    _walletChanges.add(wallet);
  }

  @override
  Future<void> toggleFavorite(String hotelId) async {
    favorites = {...favorites};
    if (favorites.contains(hotelId)) {
      favorites.remove(hotelId);
    } else {
      favorites.add(hotelId);
    }
    _favoriteChanges.add(favorites);
  }

  @override
  Stream<List<Hotel>> watchHotels() => Stream.value(catalog);

  @override
  Stream<List<Hotel>> watchOwnedHotels() =>
      Stream.value([ownedHotel ?? catalog.first]);

  @override
  Stream<List<HotelBooking>> watchHotelBookings(Hotel hotel) => Stream.value([
    HotelBooking(
      id: 'booking-1',
      hotelId: hotel.id ?? '',
      hotelName: hotel.name,
      hotelLocation: hotel.location,
      startDay: 21000,
      endDay: 21002,
      nightlyRate: hotel.nightlyRate,
    ),
  ]);

  @override
  Stream<List<HotelBooking>> watchGuestBookings() async* {
    yield guestTrips;
    yield* _guestTripsChanges.stream;
  }

  @override
  Stream<Set<int>> watchUnavailableDays(Hotel hotel) =>
      availabilityUpdates ?? Stream.value(unavailableDays);

  @override
  Future<void> addHotel(Hotel hotel) async {
    savedHotel = hotel;
  }

  @override
  Future<void> updateHotel(Hotel hotel) async {
    if (failHotelUpdate) throw StateError('Update rejected');
    savedHotel = hotel;
  }

  @override
  Future<void> deleteHotel(String hotelId) async {}

  @override
  Future<String> bookStay(
    Hotel hotel,
    StayDates dates, {
    int guests = 1,
    SavedCard? paymentCard,
  }) async {
    if (stayUnavailable) throw const StayUnavailable();
    final sub = dates.nightCount * hotel.nightlyRate;
    final fee = (sub * 0.08).round();
    final total = sub + hotel.cleaningFee + fee;
    if (paymentCard == null && wallet.balance < total) {
      throw const InsufficientFundsException();
    }
    bookedDates = dates;
    bookedGuests = guests;
    if (paymentCard == null) {
      wallet = wallet.copyWith(balance: wallet.balance - total);
      _walletChanges.add(wallet);
    }
    final booking = HotelBooking(
      id: 'test-reference',
      hotelId: hotel.id ?? '',
      hotelName: hotel.name,
      hotelLocation: hotel.location,
      propertyType: hotel.propertyType,
      guestsCount: guests,
      startDay: dates.startDay,
      endDay: dates.endDay,
      nightlyRate: hotel.nightlyRate,
      cleaningFee: hotel.cleaningFee,
      serviceFee: (dates.nightCount * hotel.nightlyRate * 0.08).round(),
    );
    guestTrips = [booking, ...guestTrips];
    _guestTripsChanges.add(guestTrips);
    return booking.id;
  }

  @override
  Future<void> cancelBooking(HotelBooking booking) async {
    guestTrips = [
      for (final item in guestTrips)
        if (item.id == booking.id)
          HotelBooking(
            id: item.id,
            hotelId: item.hotelId,
            hotelName: item.hotelName,
            hotelLocation: item.hotelLocation,
            guestsCount: item.guestsCount,
            startDay: item.startDay,
            endDay: item.endDay,
            nightlyRate: item.nightlyRate,
            cleaningFee: item.cleaningFee,
            serviceFee: item.serviceFee,
            status: 'cancelled',
          )
        else
          item,
    ];
    _guestTripsChanges.add(guestTrips);
  }
}

Widget _wrapApp(AuthService auth, FakeHotelRepository hotels) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: AuthGate(authService: auth, hotelRepository: hotels),
  );
}

void main() {
  StripeBookingSandbox.debugEnabledOverride = false;
  testWidgets('Owners can edit a listing and retry a rejected save', (tester) async {
    final repository = FakeHotelRepository();
    const originalPhotos = ['images/home.jpg', ''];
    repository.ownedHotel = repository.catalog.first.copyWith(
      imageUrls: originalPhotos,
      rating: 4.3,
      reviewCount: 27,
    );
    repository.failHotelUpdate = true;

    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: OwnerHotels(repository: repository))),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Editar anuncio'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Opciones de foto 2'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Usar como portada'));
    await tester.pumpAndSettle();

    final title = find.widgetWithText(
      TextFormField,
      'Título del anuncio o nombre del hotel',
    );
    final description = find.widgetWithText(TextFormField, 'Descripción');
    await tester.ensureVisible(title);
    await tester.enterText(title, 'Centro histórico renovado');
    await tester.ensureVisible(description);
    await tester.enterText(description, 'Habitaciones renovadas cerca del centro.');
    final save = find.text('Guardar cambios');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(find.text('Editar alojamiento'), findsOneWidget);
    expect(find.text('No se pudo guardar el alojamiento.'), findsOneWidget);
    expect(repository.savedHotel, isNull);

    repository.failHotelUpdate = false;
    await tester.tap(save);
    await tester.pumpAndSettle();

    final saved = repository.savedHotel!;
    expect(saved.id, repository.ownedHotel!.id);
    expect(saved.name, 'Centro histórico renovado');
    expect(saved.description, 'Habitaciones renovadas cerca del centro.');
    expect(saved.imageUrls, originalPhotos.reversed);
    expect(saved.rating, 4.3);
    expect(saved.reviewCount, 27);
    expect(find.text('Anuncio actualizado.'), findsOneWidget);
  });

  testWidgets(
    'Google sign-in starts without email or password',
    (tester) async {
      final auth = FakeAuthService();
      addTearDown(auth.dispose);

      await tester.pumpWidget(
        MaterialApp(home: SignIn(authService: auth, onShowSignUp: () {})),
      );

      final button = find.text('Continuar con Google');
      await tester.scrollUntilVisible(
        button,
        120,
        scrollable: find.descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        ).first,
      );
      await tester.tap(button);
      await tester.pumpAndSettle();

      expect(auth.currentUser?.email, 'google@example.com');
    },
    variant: const TargetPlatformVariant({TargetPlatform.android}),
  );

  testWidgets('Wallet quick top-ups show contrasting labels and apply credit', (
    tester,
  ) async {
    final hotels = FakeHotelRepository();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: WalletPage(
            repository: hotels,
            walletStream: hotels.watchWallet(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final quickTopUp = find.widgetWithText(ActionChip, r'+$200');
    final chip = tester.widget<ActionChip>(quickTopUp);
    expect(chip.color?.resolve({}), AppTheme.brandBlue);
    expect((chip.label as Text).style?.color, AppTheme.brandDark);
    await tester.tap(quickTopUp);
    await tester.pumpAndSettle();
    expect(find.text(r'$5200 MXN'), findsOneWidget);
  });

  testWidgets('Guest home opens the travel assistant from the banner', (
    tester,
  ) async {
    final auth = FakeAuthService(
      initialUser: const AuthUser(email: 'guest@example.com'),
    );
    await tester.pumpWidget(_wrapApp(auth, FakeHotelRepository()));
    await tester.pumpAndSettle();

    final assistant = find.text('Asistente de viajes').hitTestable();
    expect(assistant, findsOneWidget);
    await tester.tap(assistant);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Asistente de viajes'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Billetera').hitTestable());
    await tester.pumpAndSettle();
    final quickAction = find.byTooltip('Abrir asistente de viajes');
    expect(quickAction.hitTestable(), findsOneWidget);
    await tester.tap(quickAction);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Asistente de viajes'), findsOneWidget);
    await auth.dispose();
  });

  testWidgets('Availability disables booking only for occupied nights', (tester) async {
    final updates = StreamController<Set<int>>();
    addTearDown(updates.close);
    final hotels = FakeHotelRepository()..availabilityUpdates = updates.stream;
    final today = DateUtils.dateOnly(DateTime.now());
    final checkout = DateTime(today.year, today.month, today.day + 2);
    await tester.pumpWidget(
      MaterialApp(
        home: BookStay(
          hotel: hotels.catalog.first,
          repository: hotels,
          initialRange: DateTimeRange(start: today, end: checkout),
        ),
      ),
    );
    expect(find.text('Comprobando disponibilidad…'), findsOneWidget);

    final confirm = find.widgetWithText(FilledButton, 'Confirmar reserva');
    updates.add({StayDates.calendarDay(checkout) - 1});
    await tester.pumpAndSettle();
    expect(find.text('Hay noches ocupadas. Elige otras fechas.'), findsOneWidget);
    await tester.scrollUntilVisible(confirm, 200);
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
    expect(hotels.bookedDates, isNull);

    updates.add({StayDates.calendarDay(checkout)});
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(confirm).onPressed, isNotNull);

    updates.addError(StateError('Availability offline'));
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
  });

  testWidgets('Prefilled stay dates require the guest to confirm', (tester) async {
    final hotels = FakeHotelRepository();
    final today = DateUtils.dateOnly(DateTime.now());
    await tester.pumpWidget(
      MaterialApp(
        home: BookStay(
          hotel: hotels.catalog.first,
          repository: hotels,
          initialRange: DateTimeRange(
            start: today,
            end: DateTime(today.year, today.month, today.day + 2),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('2 noches · 2400 MXN'), findsOneWidget);
    expect(hotels.bookedDates, isNull);
    final confirm = find.widgetWithText(FilledButton, 'Confirmar reserva');
    await tester.scrollUntilVisible(confirm, 200);
    expect(tester.widget<FilledButton>(confirm).onPressed, isNotNull);
    expect(hotels.bookedDates, isNull);
  });

  testWidgets(
    'App opens on SignIn first, and logging in goes straight to catalog without role prompt',
    (tester) async {
      final auth = FakeAuthService();
      final hotels = FakeHotelRepository();
      await tester.pumpWidget(_wrapApp(auth, hotels));
      await tester.pumpAndSettle();

      // Abre primero en Login y bloquea Home hasta iniciar sesión
      expect(find.byType(SignIn), findsOneWidget);
      expect(find.byType(Home), findsNothing);

      await tester.enterText(
        find.byType(TextFormField).at(0),
        'viajero@example.com',
      );
      await tester.enterText(find.byType(TextFormField).at(1), 'password123');
      await tester.tap(find.widgetWithText(FilledButton, 'Iniciar sesión'));
      await tester.pumpAndSettle();

      // Al iniciar sesión entra directo al catálogo sin preguntar "¿eres propietario?"
      expect(find.byType(Home), findsOneWidget);
      expect(find.text('Hotel Centro'), findsWidgets);

      // Filtrado por categoría Casas
      await tester.tap(find.text('Casas'));
      await tester.pumpAndSettle();
      expect(find.text('Casa Valle'), findsWidgets);
      expect(find.text('Hotel Centro'), findsNothing);

      await tester.tap(find.text('Casa Valle').first);
      await tester.pumpAndSettle();
      expect(find.byType(HotelDetail), findsOneWidget);

      await auth.dispose();
    },
  );

  testWidgets(
    'Users can switch between Viajero and Propietario modes from Perfil',
    (tester) async {
      final auth = FakeAuthService(
        initialUser: const AuthUser(
          email: 'owner@example.com',
          displayName: 'Laura',
        ),
      );
      final hotels = FakeHotelRepository(role: AccountRole.guest);
      await tester.pumpWidget(_wrapApp(auth, hotels));
      await tester.pumpAndSettle();

      // Viajero ve directamente los alojamientos sin preguntas
      expect(find.text('Hotel Centro'), findsWidgets);

      // Va a Perfil y cambia a modo anfitrión (Propietario)
      await tester.tap(find.text('Perfil'));
      await tester.pumpAndSettle();
      expect(find.text('Te damos la bienvenida, Laura'), findsOneWidget);
      await tester.tap(find.text('Cambiar a modo anfitrión'));
      await tester.pumpAndSettle();

      expect(hotels.role, AccountRole.owner);
      expect(find.text('Mis alojamientos'), findsOneWidget);

      // Revisa las reservas de su hotel
      await tester.tap(find.text('Ver reservas'));
      await tester.pumpAndSettle();
      expect(find.text('Reservas de Hotel Centro'), findsOneWidget);
      expect(find.text('Folio: booking-1'), findsOneWidget);
      expect(find.textContaining('2400 MXN'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Vuelve a modo viajero desde Perfil
      await tester.tap(find.text('Perfil'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cambiar a modo viajero'));
      await tester.pumpAndSettle();
      expect(hotels.role, AccountRole.guest);
      expect(find.text('Hotel Centro'), findsWidgets);

      await auth.dispose();
    },
  );

  testWidgets(
    'Guests can book a stay, view price breakdown, and see it in Mis Viajes',
    (tester) async {
      final auth = FakeAuthService(
        initialUser: const AuthUser(email: 'guest@example.com'),
      );
      final hotels = FakeHotelRepository()..stayUnavailable = true;
      await tester.pumpWidget(_wrapApp(auth, hotels));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Hotel Centro').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reservar'));
      await tester.pumpAndSettle();

      final confirm = find.widgetWithText(FilledButton, 'Confirmar reserva');
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      await tester.tap(find.text('Elegir fechas'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.edit_outlined));
      await tester.pumpAndSettle();

      final today = DateTime.now();
      final dialog = find.byType(DateRangePickerDialog);
      final format = MaterialLocalizations.of(
        tester.element(dialog),
      ).formatCompactDate;
      final fields = find.descendant(
        of: dialog,
        matching: find.byType(TextField),
      );
      await tester.enterText(fields.at(0), format(today));
      await tester.enterText(
        fields.at(1),
        format(DateTime(today.year, today.month, today.day + 2)),
      );
      await tester.tap(
        find.descendant(of: dialog, matching: find.text('Elegir fechas')),
      );
      await tester.pumpAndSettle();
      expect(find.text('2 noches · 2400 MXN'), findsOneWidget);

      await tester.ensureVisible(confirm);
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(
        find.text('Hay noches ocupadas. Elige otras fechas.'),
        findsOneWidget,
      );

      hotels.stayUnavailable = false;
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(hotels.bookedDates?.nightCount, 2);
      expect(find.text('Folio: test-reference'), findsOneWidget);

      // Navega directo a la pestaña Mis Viajes
      await tester.tap(find.text('Ver en Mis Viajes'));
      await tester.pumpAndSettle();
      expect(find.text('Folio: test-reference'), findsOneWidget);

      await auth.dispose();
    },
  );

  testWidgets('Owner publishing validates and saves house or hotel listing', (
    tester,
  ) async {
    final auth = FakeAuthService(
      initialUser: const AuthUser(email: 'owner@example.com'),
    );
    final hotels = FakeHotelRepository(role: AccountRole.owner);
    await tester.pumpWidget(_wrapApp(auth, hotels));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Agregar hotel'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), '  Cabaña Sierra  ');
    await tester.enterText(fields.at(1), 'Oaxaca');
    await tester.enterText(fields.at(2), 'Cabaña entera con vista a la sierra.');
    await tester.enterText(fields.at(3), '0');

    final save = find.text('Guardar hotel');
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(hotels.savedHotel, isNull);

    await tester.ensureVisible(fields.at(3));
    await tester.enterText(fields.at(3), '1850');
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(hotels.savedHotel?.name, 'Cabaña Sierra');
    expect(hotels.savedHotel?.nightlyRate, 1850);
    expect(find.text('Alojamiento publicado.'), findsOneWidget);
    await auth.dispose();
  });

  testWidgets(
    'Sign-up can register directly as Propietario or Viajero and reset works',
    (tester) async {
      final auth = FakeAuthService()
        ..signInError = 'Correo electrónico o contraseña incorrectos.';
      final hotels = FakeHotelRepository();
      await tester.pumpWidget(_wrapApp(auth, hotels));
      await tester.pumpAndSettle();
      expect(find.byType(SignIn), findsOneWidget);

      await tester.enterText(
        find.byType(TextFormField).at(0),
        'alex@example.com',
      );
      await tester.enterText(find.byType(TextFormField).at(1), 'password123');
      await tester.tap(find.widgetWithText(FilledButton, 'Iniciar sesión'));
      await tester.pumpAndSettle();
      expect(
        find.text('Correo electrónico o contraseña incorrectos.'),
        findsOneWidget,
      );

      await tester.tap(find.text('¿Olvidaste tu contraseña?'));
      await tester.pumpAndSettle();
      expect(auth.resetEmail, 'alex@example.com');

      // Registro directo como Propietario usando el switch opcional
      await tester.tap(find.text('Regístrate'));
      await tester.pumpAndSettle();
      expect(find.byType(SignUp), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).at(0), 'Alex Host');
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'alex@example.com',
      );
      await tester.enterText(find.byType(TextFormField).at(2), 'password123');
      await tester.tap(find.text('Soy propietario de hotel o casa'));
      await tester.pumpAndSettle();

      final accept = find.text('Registrarse');
      await tester.ensureVisible(accept);
      await tester.tap(accept);
      await tester.pumpAndSettle();

      // Entra directo a su panel de Propietario
      expect(hotels.role, AccountRole.owner);
      expect(find.text('Mis alojamientos'), findsOneWidget);

      await auth.dispose();
    },
  );
}
