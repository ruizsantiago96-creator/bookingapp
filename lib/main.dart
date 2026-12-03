import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

import 'auth/auth_gate.dart';
import 'firebase_options.dart';
import 'services/push_notifications.dart';
import 'services/stripe_booking_sandbox.dart';
import 'theme/app_theme.dart';

final _messengerKey = GlobalKey<ScaffoldMessengerState>();

// Punto de entrada de la app: inicializa Firebase, emuladores opcionales y notificaciones push.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final options = DefaultFirebaseOptions.currentPlatform;
  await Firebase.initializeApp(
    options: StripeBookingSandbox.emulatorEnabled
        ? options.copyWith(projectId: StripeBookingSandbox.projectId)
        : options,
  );
  if (StripeBookingSandbox.emulatorEnabled) {
    await StripeBookingSandbox.connect();
  }
  runApp(const MyApp());
  if (!StripeBookingSandbox.emulatorEnabled && PushNotifications.supported) {
    unawaited(_listenForPushNotifications());
  }
}

// Escucha notificaciones push en primer plano y las muestra en un SnackBar.
Future<void> _listenForPushNotifications() async {
  try {
    if (!await FirebaseMessaging.instance.isSupported()) return;
    FirebaseMessaging.onMessage.listen((message) async {
      final notification = message.notification;
      if (notification == null || !await PushNotifications.isEnabled()) return;
      final text = [
        ?notification.title,
        ?notification.body,
      ].where((part) => part.trim().isNotEmpty).join('\n');
      if (text.isNotEmpty) {
        _messengerKey.currentState?.showSnackBar(
          SnackBar(
            content: Text(text, maxLines: 4, overflow: TextOverflow.ellipsis),
          ),
        );
      }
    });
  } catch (error) {
    debugPrint('Could not start the push notification listener: $error');
  }
}

// Widget raíz: configura el tema visual y delega la sesión a AuthGate.
class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Estancias & Hoteles',
      scaffoldMessengerKey: _messengerKey,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: const AuthGate(),
    );
  }
}
