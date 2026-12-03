import 'package:flutter/material.dart';

// Botón reutilizable de "Continuar con Google" con ícono oficial y estilo blanco redondeado.
class GoogleSignInButton extends StatelessWidget {
  const GoogleSignInButton({super.key, required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(220, 44),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF1F1F1F),
        side: const BorderSide(color: Color(0xFF747775)),
      ),
      icon: Image.asset('images/google-g.png', width: 18, height: 18),
      label: const Text('Continuar con Google'),
    );
  }
}
