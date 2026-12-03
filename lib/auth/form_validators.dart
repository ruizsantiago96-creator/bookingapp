// Validadores reutilizables para los formularios de Login y Registro.
// Devuelven null si el texto es válido, o un mensaje de error en español si falta algo.
String? validateEmail(String? value) {
  final email = value?.trim() ?? '';
  if (email.isEmpty) return 'Escribe tu correo electrónico.';
  if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
    return 'Escribe un correo electrónico válido.';
  }
  return null;
}

// Valida que la contraseña no esté vacía y tenga al menos 6 caracteres (mínimo de Firebase).
String? validatePassword(String? value) {
  if (value == null || value.isEmpty) return 'Escribe tu contraseña.';
  if (value.length < 6) return 'Usa al menos 6 caracteres.';
  return null;
}
