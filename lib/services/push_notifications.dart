import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'stripe_booking_sandbox.dart';

// Servicio para activar, registrar y desactivar notificaciones push con Firebase Cloud Messaging (FCM).
class PushNotifications {
  static const _registrationKey = 'booking_push_registration';
  static const _webVapidKey = String.fromEnvironment('FCM_WEB_VAPID_KEY');
  static final _preferences = SharedPreferencesAsync();
  static Future<String?>? _enabling;

  static bool get supported =>
      !StripeBookingSandbox.emulatorEnabled &&
      Firebase.apps.isNotEmpty &&
      (kIsWeb || defaultTargetPlatform == TargetPlatform.android);

  static CollectionReference<Map<String, dynamic>> get _devices =>
      FirebaseFirestore.instance.collection('bookingPushDevices');

  static Future<String?> _fidFor(String uid) async {
    final registration = await _preferences.getString(_registrationKey);
    final prefix = '$uid/';
    return registration != null && registration.startsWith(prefix)
        ? registration.substring(prefix.length)
        : null;
  }

  static Future<bool> isEnabled() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return uid != null && await _fidFor(uid) != null;
  }

  static Future<String?> enable() async {
    final enabling = _enabling ??= _register();
    try {
      return await enabling;
    } finally {
      if (identical(_enabling, enabling)) _enabling = null;
    }
  }

  static Future<String?> _register() async {
    if (kIsWeb && _webVapidKey.isEmpty) {
      return 'Las notificaciones web aún no están configuradas.';
    }
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return 'Inicia sesión para activar las notificaciones.';

    final messaging = FirebaseMessaging.instance;
    final settings = await messaging.requestPermission();
    if (settings.authorizationStatus != AuthorizationStatus.authorized) {
      return 'Permite las notificaciones en los ajustes del dispositivo o navegador.';
    }
    final registrations = StreamIterator(messaging.onRegistered);
    try {
      final registered = registrations.moveNext();
      await messaging.register(vapidKey: kIsWeb ? _webVapidKey : null);
      if (!await registered.timeout(const Duration(seconds: 15))) {
        throw StateError('FCM registration stream closed');
      }
      final fid = registrations.current;
      await _preferences.setString(_registrationKey, '$uid/$fid');
      try {
        await _devices.doc(fid).set({
          'uid': uid,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } catch (_) {
        await _preferences.remove(_registrationKey);
        rethrow;
      }
    } finally {
      await registrations.cancel();
    }
    return null;
  }

  static Future<void> disable() async {
    if (!supported) return;
    final enabling = _enabling;
    if (enabling != null) {
      try {
        await enabling;
      } catch (_) {
        // Continue cleanup even if registration failed.
      }
    }
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final fid = await _fidFor(uid);
    if (fid == null) return;

    // Unregister first to stop delivery even if Firestore is unavailable.
    await FirebaseMessaging.instance.unregister().timeout(
      const Duration(seconds: 15),
    );
    await _devices.doc(fid).delete().timeout(const Duration(seconds: 15));
    await _preferences.remove(_registrationKey);
  }
}
