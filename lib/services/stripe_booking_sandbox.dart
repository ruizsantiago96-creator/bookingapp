import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../hotels/hotel_repository.dart';

class StripeCheckoutException implements Exception {
  const StripeCheckoutException(this.message);
  final String message;

  @override
  String toString() => message;
}

// Cliente de pagos con Stripe Checkout (conectado al backend en Vercel).
class StripeBookingSandbox {
  /// Pasa tu URL pública de Vercel/Render con:
  /// `--dart-define=STRIPE_BACKEND_URL=https://tu-app.vercel.app`
  /// o pégala aquí como valor por defecto cuando la despliegues.
  static const String _defaultBackendUrl =
      'https://bookingapp-rho-sand.vercel.app';
  static const String _envBackendUrl = String.fromEnvironment(
    'STRIPE_BACKEND_URL',
  );

  /// Permite desactivar Stripe en pruebas unitarias sin afectar Android/Web.
  @visibleForTesting
  static bool? debugEnabledOverride;

  static String get cloudBackendUrl {
    final env = _envBackendUrl.trim();
    final raw = env.isNotEmpty ? env : _defaultBackendUrl.trim();
    return raw.endsWith('/') ? raw.substring(0, raw.length - 1) : raw;
  }

  static bool get cloudBackendEnabled => cloudBackendUrl.isNotEmpty;

  static const bool emulatorEnabled =
      kDebugMode && kIsWeb && bool.fromEnvironment('STRIPE_BOOKING_SANDBOX');

  static bool get enabled =>
      debugEnabledOverride ?? (emulatorEnabled || cloudBackendEnabled);

  static const projectId = 'demo-bookingapp-stripe';

  static FirebaseFirestore get _firestore => FirebaseFirestore.instance;

  static Future<void> connect() async {
    if (!emulatorEnabled) return;
    await FirebaseAuth.instance.useAuthEmulator('localhost', 9099);
    _firestore.settings = const Settings(persistenceEnabled: false);
    _firestore.useFirestoreEmulator('localhost', 8081);
    FirebaseFunctions.instance.useFunctionsEmulator('localhost', 5001);
  }

  static String newAttemptId() =>
      _firestore.collection('stripeBookingCheckouts').doc().id;

  // Crea o recupera una sesión de pago en Stripe Checkout para la reserva actual.
  static Future<({String id, String status, Uri? url, int? amount})> create({
    required String attemptId,
    required String hotelId,
    required StayDates dates,
    required int guests,
  }) async {
    if (cloudBackendEnabled) {
      // Obtenemos el JWT (ID Token) de Firebase del usuario actual para que Vercel sepa quién paga.
      final token = await FirebaseAuth.instance.currentUser?.getIdToken();
      if (token == null || token.isEmpty) {
        throw const StripeCheckoutException(
          'Inicia sesión para continuar con el pago.',
        );
      }

      // Petición HTTP POST al endpoint /api/create-checkout enviando la reserva en JSON.
      final uri = Uri.parse('$cloudBackendUrl/api/create-checkout');
      final response = await http.post(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'attemptId': attemptId,
          'hotelId': hotelId,
          'startDay': dates.startDay,
          'endDay': dates.endDay,
          'guests': guests,
        }),
      );

      final dynamic decoded = response.body.isNotEmpty
          ? jsonDecode(response.body)
          : const <String, dynamic>{};
      final data = decoded is Map<String, dynamic>
          ? decoded
          : const <String, dynamic>{};

      if (response.statusCode >= 400) {
        throw StripeCheckoutException(
          (data['error'] as String?) ??
              'No se pudo preparar el pago de prueba.',
        );
      }

      final url = Uri.tryParse(data['checkoutUrl'] as String? ?? '');
      return (
        id: data['checkoutId'] as String,
        status: data['status'] as String,
        url: url?.scheme == 'https' && url?.host == 'checkout.stripe.com'
            ? url
            : null,
        amount: (data['amount'] as num?)?.toInt(),
      );
    }

    final result = await FirebaseFunctions.instance
        .httpsCallable('createStripeBookingCheckout')
        .call<Map<String, dynamic>>({
          'attemptId': attemptId,
          'hotelId': hotelId,
          'startDay': dates.startDay,
          'endDay': dates.endDay,
          'guests': guests,
        });
    final data = result.data;
    final url = Uri.tryParse(data['checkoutUrl'] as String? ?? '');
    return (
      id: data['checkoutId'] as String,
      status: data['status'] as String,
      url: url?.scheme == 'https' && url?.host == 'checkout.stripe.com'
          ? url
          : null,
      amount: (data['amount'] as num?)?.toInt(),
    );
  }

  // Observa el estado del pago en tiempo real (polling al backend en la nube o Firestore local).
  static Stream<String?> watchStatus(String checkoutId) {
    if (!cloudBackendEnabled) {
      return _firestore
          .collection('stripeBookingCheckouts')
          .doc(checkoutId)
          .snapshots()
          .map((snapshot) => snapshot.data()?['status'] as String?);
    }
    return _pollCloudStatus(checkoutId);
  }

  // Consulta periódicamente (polling cada 2 s) el estado del pago en /api/checkout-status.
  static Stream<String?> _pollCloudStatus(String checkoutId) async* {
    final uri = Uri.parse(
      '$cloudBackendUrl/api/checkout-status?checkoutId=$checkoutId',
    );
    while (true) {
      final token = await FirebaseAuth.instance.currentUser?.getIdToken();
      if (token != null && token.isNotEmpty) {
        final response = await http.get(
          uri,
          headers: {'Authorization': 'Bearer $token'},
        );
        if (response.statusCode == 200 && response.body.isNotEmpty) {
          final decoded = jsonDecode(response.body);
          if (decoded is Map<String, dynamic>) {
            final status = decoded['status'] as String?;
            yield status;
            if (status == 'confirmed' ||
                status == 'failed' ||
                status == 'expired') {
              return;
            }
          }
        }
      }
      await Future<void>.delayed(const Duration(seconds: 2));
    }
  }

  // Abre la página segura de Stripe Checkout en otra pestaña (Web) o navegador externo (Android).
  static Future<bool> openCheckout(Uri url) => launchUrl(
    url,
    mode: kIsWeb ? LaunchMode.platformDefault : LaunchMode.externalApplication,
    webOnlyWindowName: '_blank',
  );
}
