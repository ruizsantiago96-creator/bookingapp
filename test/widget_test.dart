import 'dart:async';

import 'package:bookingapp/auth/auth_gate.dart';
import 'package:bookingapp/auth/auth_service.dart';
import 'package:bookingapp/hotels/hotel.dart';
import 'package:bookingapp/hotels/hotel_repository.dart';
import 'package:bookingapp/pages/home.dart';
import 'package:bookingapp/pages/hotel_detail.dart';
import 'package:bookingapp/pages/sign_in.dart';
import 'package:bookingapp/pages/sign_up.dart';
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
  Future<void> signOut() async {
    _user = null;
    _changes.add(null);
  }

  Future<void> dispose() => _changes.close();
}

class FakeHotelRepository implements HotelRepository {
  Hotel? savedHotel;

  @override
  Stream<List<Hotel>> watchHotels() => Stream.value(const [
    Hotel(
      name: 'Hotel Centro',
      location: 'Puebla',
      description: 'Habitaciones cerca del centro histórico.',
      nightlyRate: 1200,
    ),
  ]);

  @override
  Future<void> addHotel(Hotel hotel) async {
    savedHotel = hotel;
  }
}

void main() {
  testWidgets('Hotel publishing validates and saves the form', (tester) async {
    final auth = FakeAuthService(
      initialUser: const AuthUser(email: 'owner@example.com'),
    );
    final hotels = FakeHotelRepository();
    await tester.pumpWidget(
      MaterialApp(home: AuthGate(authService: auth, hotelRepository: hotels)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Agregar hotel'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), '  Hotel Sierra  ');
    await tester.enterText(fields.at(1), 'Oaxaca');
    await tester.enterText(fields.at(2), 'Habitaciones con vista a la sierra.');
    await tester.enterText(fields.at(3), '0');
    final save = find.text('Guardar hotel');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(hotels.savedHotel, isNull);

    await tester.enterText(fields.at(3), '850');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(hotels.savedHotel?.name, 'Hotel Sierra');
    expect(hotels.savedHotel?.nightlyRate, 850);
    expect(find.text('Hotel guardado.'), findsOneWidget);
    await auth.dispose();
  });

  testWidgets('Registration unlocks home and hotel details', (tester) async {
    final auth = FakeAuthService();
    await tester.pumpWidget(
      MaterialApp(
        home: AuthGate(
          authService: auth,
          hotelRepository: FakeHotelRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(SignIn), findsOneWidget);
    expect(find.byType(Home), findsNothing);
    expect(find.byType(HotelDetail), findsNothing);

    await tester.tap(find.text('¿No tienes cuenta? Regístrate'));
    await tester.pumpAndSettle();
    expect(find.byType(SignUp), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'Alex');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'alex@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(2), 'password123');
    await tester.enterText(find.byType(TextFormField).at(3), 'password123');
    await tester.ensureVisible(find.text('Crear cuenta'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Crear cuenta'));
    await tester.pumpAndSettle();

    expect(find.byType(Home), findsOneWidget);
    expect(find.byType(SignUp), findsNothing);
    expect(find.text('Te damos la bienvenida, Alex'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Hotel Centro'), 200);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hotel Centro'));
    await tester.pumpAndSettle();
    expect(find.byType(HotelDetail), findsOneWidget);
    expect(find.text('1200 MXN por noche'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Cerrar sesión'), -200);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cerrar sesión'));
    await tester.pumpAndSettle();
    expect(find.byType(SignIn), findsOneWidget);
    expect(find.byType(Home), findsNothing);
    await auth.dispose();
  });

  testWidgets('Login unlocks home and logout locks it again', (tester) async {
    final auth = FakeAuthService();
    await tester.pumpWidget(
      MaterialApp(
        home: AuthGate(
          authService: auth,
          hotelRepository: FakeHotelRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'alex@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'password123');
    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Iniciar sesión'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Iniciar sesión'));
    await tester.pumpAndSettle();

    expect(find.byType(Home), findsOneWidget);
    expect(find.text('Te damos la bienvenida, Viajero'), findsOneWidget);
    await tester.tap(find.text('Cerrar sesión'));
    await tester.pumpAndSettle();
    expect(find.byType(SignIn), findsOneWidget);
    expect(find.byType(Home), findsNothing);
    await auth.dispose();
  });

  testWidgets('Existing session opens home directly', (tester) async {
    final auth = FakeAuthService(
      initialUser: const AuthUser(
        email: 'alex@example.com',
        displayName: 'Alex',
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: AuthGate(
          authService: auth,
          hotelRepository: FakeHotelRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(Home), findsOneWidget);
    expect(find.byType(SignIn), findsNothing);
    await auth.dispose();
  });

  testWidgets('Sign-in error keeps home locked and reset remains available', (
    tester,
  ) async {
    final auth = FakeAuthService()
      ..signInError = 'Correo electrónico o contraseña incorrectos.';
    await tester.pumpWidget(
      MaterialApp(
        home: AuthGate(
          authService: auth,
          hotelRepository: FakeHotelRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'alex@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'password123');
    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Iniciar sesión'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Iniciar sesión'));
    await tester.pumpAndSettle();
    expect(
      find.text('Correo electrónico o contraseña incorrectos.'),
      findsOneWidget,
    );
    expect(find.byType(Home), findsNothing);

    await tester.tap(find.text('¿Olvidaste tu contraseña?'));
    await tester.pumpAndSettle();
    expect(auth.resetEmail, 'alex@example.com');
    expect(
      find.text(
        'Si existe una cuenta con este correo, se envió un enlace para restablecer la contraseña.',
      ),
      findsOneWidget,
    );
    await auth.dispose();
  });

  testWidgets('An expired session closes an open hotel detail', (tester) async {
    final auth = FakeAuthService(
      initialUser: const AuthUser(
        email: 'alex@example.com',
        displayName: 'Alex',
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: AuthGate(
          authService: auth,
          hotelRepository: FakeHotelRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Hotel Centro'), 200);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hotel Centro'));
    await tester.pumpAndSettle();
    expect(find.byType(HotelDetail), findsOneWidget);
    expect(find.text('1200 MXN por noche'), findsOneWidget);

    await auth.signOut();
    await tester.pumpAndSettle();
    expect(find.byType(SignIn), findsOneWidget);
    expect(find.byType(HotelDetail), findsNothing);
    await auth.dispose();
  });
}
