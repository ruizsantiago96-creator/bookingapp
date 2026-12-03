import 'package:flutter/material.dart';

import '../auth/auth_service.dart';
import '../auth/form_validators.dart';
import '../theme/app_theme.dart';
import '../hotels/hotel_repository.dart';
import '../widgets/google_sign_in_button.dart';

// Pantalla de registro de cuenta nueva con nombre, correo, contraseña y acceso con Google.
class SignUp extends StatefulWidget {
  const SignUp({
    super.key,
    this.authService,
    this.hotelRepository,
    required this.onShowSignIn,
  });

  final AuthService? authService;
  final HotelRepository? hotelRepository;
  final VoidCallback onShowSignIn;

  @override
  State<SignUp> createState() => _SignUpState();
}

class _SignUpState extends State<SignUp> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  late final AuthService _auth;
  bool _registerAsOwner = false;
  bool _busy = false;
  bool _obscure = true;
  String? _error;


  @override
  void initState() {
    super.initState();
    _auth = widget.authService ?? FirebaseAuthService();
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit({bool withGoogle = false}) async {
    if (_busy || (!withGoogle && !_formKey.currentState!.validate())) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (withGoogle) {
        if (!await _auth.signInWithGoogle()) return;
      } else {
        await _auth.signUp(
          name: _name.text.trim(),
          email: _email.text.trim(),
          password: _password.text,
        );
      }
      final repo = widget.hotelRepository;
      if (_registerAsOwner && repo != null) {
        await repo.setRole(AccountRole.owner);
      }
    } on AuthFailure catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'No se pudo crear tu cuenta.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  InputDecoration _softDecoration({
    required String hint,
    required IconData icon,
    Widget? suffix,
  }) {
    return InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: AppTheme.inputSoft,
      prefixIcon: Icon(icon, color: AppTheme.brandWine),
      suffixIcon: suffix,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppTheme.brandWine, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 22,
                ),
                children: [
                  const SizedBox(height: 8),
                  Center(
                    child: Container(
                      width: 132,
                      height: 132,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppTheme.brandRose,
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.brandWine.withValues(alpha: 0.12),
                            blurRadius: 24,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.send_rounded,
                        size: 62,
                        color: AppTheme.brandWine,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Crear cuenta',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.brandDark,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Ingresa tus datos para continuar.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14.5, color: AppTheme.neutralGray),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Nombre',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _name,
                    enabled: !_busy,
                    autofillHints: const [AutofillHints.name],
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    decoration: _softDecoration(
                      hint: 'Tu nombre completo',
                      icon: Icons.person_rounded,
                    ),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Escribe tu nombre.'
                        : null,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Correo electrónico',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _email,
                    enabled: !_busy,
                    autofillHints: const [AutofillHints.email],
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    decoration: _softDecoration(
                      hint: 'Escribe tu correo',
                      icon: Icons.email_rounded,
                    ),
                    validator: validateEmail,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Contraseña',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _password,
                    enabled: !_busy,
                    autofillHints: const [AutofillHints.newPassword],
                    obscureText: _obscure,
                    textInputAction: TextInputAction.done,
                    decoration: _softDecoration(
                      hint: 'Escribe tu contraseña',
                      icon: Icons.password_rounded,
                      suffix: IconButton(
                        onPressed: () => setState(() => _obscure = !_obscure),
                        icon: Icon(
                          _obscure
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          color: AppTheme.neutralGray,
                        ),
                      ),
                    ),
                    validator: validatePassword,
                    onFieldSubmitted: (_) => _submit(),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    value: _registerAsOwner,
                    onChanged: _busy
                        ? null
                        : (v) => setState(() => _registerAsOwner = v),
                    title: const Text(
                      'Soy propietario de hotel o casa',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: const Text(
                      'Desactivado = entras directo como viajero.',
                      style: TextStyle(fontSize: 12, color: AppTheme.neutralGray),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.red.shade700,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Center(
                    child: SizedBox(
                      width: 220,
                      height: 50,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.brandWine,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: _busy ? null : _submit,
                        child: _busy
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                'Registrarse',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                      ),
                    ),
                  ),
                  if (FirebaseAuthService.supportsGoogleSignIn) ...[
                    const SizedBox(height: 12),
                    Center(
                      child: GoogleSignInButton(
                        onPressed: _busy ? null : () => _submit(withGoogle: true),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Wrap(
                    alignment: WrapAlignment.center,
                    children: [
                      const Text(
                        '¿Ya tienes una cuenta? ',
                        style: TextStyle(color: AppTheme.neutralGray),
                      ),
                      GestureDetector(
                        onTap: _busy ? null : widget.onShowSignIn,
                        child: const Text(
                          'Iniciar sesión',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: AppTheme.brandDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
