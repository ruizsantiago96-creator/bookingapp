import 'package:flutter/material.dart';

import '../services/push_notifications.dart';

// Interruptor en Perfil para activar o desactivar notificaciones push en este dispositivo.
class PushNotificationsTile extends StatefulWidget {
  const PushNotificationsTile({super.key, required this.enabled});

  final bool enabled;

  @override
  State<PushNotificationsTile> createState() => _PushNotificationsTileState();
}

class _PushNotificationsTileState extends State<PushNotificationsTile> {
  late final _enabledPreference = PushNotifications.isEnabled();
  bool? _enabled;
  bool _saving = false;

  Future<void> _setEnabled(bool enabled) async {
    setState(() => _saving = true);
    try {
      if (enabled) {
        final notice = await PushNotifications.enable();
        if (notice != null) {
          _showNotice(notice);
          return;
        }
      } else {
        await PushNotifications.disable();
      }
      if (mounted) setState(() => _enabled = enabled);
    } catch (_) {
      _showNotice(
        'No se pudieron actualizar las notificaciones. Intenta de nuevo.',
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showNotice(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _enabledPreference,
      builder: (context, snapshot) => SwitchListTile(
        contentPadding: EdgeInsets.zero,
        secondary: const Icon(Icons.notifications_outlined),
        title: const Text('Notificaciones push'),
        subtitle: const Text('Confirmaciones y cancelaciones de reservas'),
        value: _enabled ?? snapshot.data ?? false,
        onChanged: !widget.enabled || _saving || !snapshot.hasData
            ? null
            : _setEnabled,
      ),
    );
  }
}
