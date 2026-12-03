import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../services/push_notifications.dart';

// Modelo simplificado del usuario autenticado (evita acoplar la UI directo a Firebase).
class AuthUser {
  const AuthUser({required this.email, this.displayName});

  final String? email;
  final String? displayName;
}

// Excepción controlada para mostrar errores de autenticación entendibles en pantalla.
class AuthFailure implements Exception {
  const AuthFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

// Contrato abstracto de autenticación (permite usar Firebase real o un mock en pruebas).
abstract class AuthService {
  AuthUser? get currentUser;
  Stream<AuthUser?> get userChanges;

  Future<void> signUp({
    required String name,
    required String email,
    required String password,
  });

  Future<void> signIn({required String email, required String password});
  Future<bool> signInWithGoogle();
  Future<void> sendPasswordResetEmail(String email);
  Future<void> signOut();
}

// Implementación real de AuthService conectada a Firebase Auth y Google Sign-In.
class FirebaseAuthService implements AuthService {
  FirebaseAuthService({FirebaseAuth? firebaseAuth})
    : _auth = firebaseAuth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;
  static Future<void>? _googleInitialization;

  static bool get supportsGoogleSignIn =>
      kIsWeb || defaultTargetPlatform == TargetPlatform.android;

  AuthUser? _toAuthUser(User? user) => user == null
      ? null
      : AuthUser(email: user.email, displayName: user.displayName);

  @override
  AuthUser? get currentUser => _toAuthUser(_auth.currentUser);

  @override
  Stream<AuthUser?> get userChanges => _auth.userChanges().map(_toAuthUser);

  @override
  Future<void> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    final UserCredential result;
    try {
      result = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
    } on FirebaseAuthException catch (error) {
      throw AuthFailure(_messageFor(error));
    }
    try {
      await result.user?.updateDisplayName(name);
    } on FirebaseException {
      // The account already exists; the home screen can show the email instead.
    }
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    try {
      await _auth.signInWithEmailAndPassword(email: email, password: password);
    } on FirebaseAuthException catch (error) {
      throw AuthFailure(_messageFor(error));
    }
  }

  @override
  Future<bool> signInWithGoogle() async {
    try {
      final UserCredential result;
      if (kIsWeb) {
        final provider = GoogleAuthProvider()
          ..setCustomParameters({'prompt': 'select_account'});
        result = await _auth.signInWithPopup(provider);
      } else if (defaultTargetPlatform == TargetPlatform.android) {
        final google = GoogleSignIn.instance;
        try {
          await (_googleInitialization ??= google.initialize());
        } catch (_) {
          _googleInitialization = null;
          rethrow;
        }
        final account = await google.authenticate();
        final idToken = account.authentication.idToken;
        if (idToken == null) {
          throw const AuthFailure('Google no pudo verificar tu cuenta.');
        }
        result = await _auth.signInWithCredential(
          GoogleAuthProvider.credential(idToken: idToken),
        );
      } else {
        throw const AuthFailure(
          'El acceso con Google está disponible en web y Android.',
        );
      }
      return result.additionalUserInfo?.isNewUser ?? false;
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) return false;
      final configError =
          error.code == GoogleSignInExceptionCode.clientConfigurationError;
      throw AuthFailure(
        configError
            ? 'El acceso con Google aún no está configurado para Android.'
            : 'No se pudo iniciar sesión con Google. Intenta de nuevo.',
      );
    } on FirebaseAuthException catch (error) {
      switch (error.code) {
        case 'popup-closed-by-user':
        case 'cancelled-popup-request':
          return false;
        case 'popup-blocked':
          throw const AuthFailure(
            'Permite las ventanas emergentes para continuar con Google.',
          );
        case 'account-exists-with-different-credential':
          throw const AuthFailure(
            'Ya hay una cuenta con ese correo. Inicia sesión con el método que usaste para crearla.',
          );
        case 'operation-not-allowed':
        case 'unauthorized-domain':
          throw const AuthFailure(
            'El acceso con Google aún no está habilitado para esta app.',
          );
        default:
          throw AuthFailure(_messageFor(error));
      }
    }
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (error) {
      throw AuthFailure(_messageFor(error));
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await PushNotifications.disable();
      await _auth.signOut();
      if (!kIsWeb && _googleInitialization != null) {
        try {
          await GoogleSignIn.instance.signOut();
        } on GoogleSignInException {
          // Firebase has already signed out this session.
        }
      }
    } on FirebaseAuthException catch (error) {
      throw AuthFailure(_messageFor(error));
    }
  }

  String _messageFor(FirebaseAuthException error) {
    switch (error.code) {
      case 'email-already-in-use':
        return 'Ya existe una cuenta con este correo electrónico.';
      case 'weak-password':
        return 'Elige una contraseña más segura.';
      case 'invalid-email':
        return 'Escribe un correo electrónico válido.';
      case 'invalid-credential':
      case 'user-not-found':
      case 'wrong-password':
        return 'Correo electrónico o contraseña incorrectos.';
      case 'too-many-requests':
        return 'Demasiados intentos. Inténtalo de nuevo más tarde.';
      case 'operation-not-allowed':
        return 'El acceso con correo electrónico no está habilitado en Firebase.';
      case 'network-request-failed':
        return 'Comprueba tu conexión a internet e inténtalo de nuevo.';
      case 'captcha-check-failed':
      case 'invalid-recaptcha-token':
      case 'missing-recaptcha-token':
      case 'recaptcha-not-enabled':
        return 'No se pudo completar la verificación de seguridad. Intenta de nuevo.';
      default:
        return 'No se pudo completar la autenticación. Inténtalo de nuevo.';
    }
  }
}
