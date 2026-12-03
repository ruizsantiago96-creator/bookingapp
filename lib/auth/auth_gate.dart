import 'package:flutter/material.dart';

import '../hotels/hotel_repository.dart';
import '../pages/home.dart';
import '../pages/sign_in.dart';
import '../pages/sign_up.dart';
import 'auth_service.dart';

// AuthGate: "Portero" de la aplicación.
// Escucha en tiempo real si el usuario tiene sesión activa o no:
// - Si está cargando, muestra un indicador de espera.
// - Si hay usuario autenticado, lo manda a la pantalla principal (Home).
// - Si no hay sesión, alterna entre Iniciar sesión (SignIn) y Registro (SignUp).
class AuthGate extends StatefulWidget {
  const AuthGate({super.key, this.authService, this.hotelRepository});

  final AuthService? authService;
  final HotelRepository? hotelRepository;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  // Servicios inyectados (o los reales de Firebase por defecto).
  late final AuthService _auth;
  late final HotelRepository _hotels;
  // Stream que avisa automáticamente cuando alguien inicia o cierra sesión.
  late final Stream<AuthUser?> _userChanges;
  // Controla si mostramos el formulario de registro en lugar del de login.
  bool _showSignUp = false;

  @override
  void initState() {
    super.initState();
    // Se ejecuta una sola vez al crear el widget para preparar los servicios.
    _auth = widget.authService ?? FirebaseAuthService();
    _hotels = widget.hotelRepository ?? FirestoreHotelRepository();
    _userChanges = _auth.userChanges;
  }

  @override
  Widget build(BuildContext context) {
    // StreamBuilder reconstruye la pantalla automáticamente cada vez que cambia _userChanges.
    return StreamBuilder<AuthUser?>(
      stream: _userChanges,
      builder: (context, snapshot) {
        // Mientras Firebase verifica si había una sesión guardada.
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        // Si ocurrió un error al leer el estado de autenticación.
        if (snapshot.hasError) {
          return const Scaffold(
            body: Center(child: Text('No se pudo comprobar la sesión.')),
          );
        }
        // Si snapshot.data NO es null, significa que sí hay un usuario conectado.
        if (snapshot.data != null) {
          _showSignUp = false;
          // Creamos un Navigator propio para la zona autenticada (Home y sus pantallas).
          return Navigator(
            key: const ValueKey('authenticated-navigation'),
            onGenerateRoute: (_) => MaterialPageRoute<void>(
              builder: (_) => Home(
                authService: _auth,
                hotelRepository: _hotels,
              ),
            ),
          );
        }
        // Si no hay sesión, mostramos Registro o Login según _showSignUp.
        return _showSignUp
            ? SignUp(
                authService: _auth,
                hotelRepository: _hotels,
                onShowSignIn: () => setState(() => _showSignUp = false),
              )
            : SignIn(
                authService: _auth,
                onShowSignUp: () => setState(() => _showSignUp = true),
              );
      },
    );
  }
}
