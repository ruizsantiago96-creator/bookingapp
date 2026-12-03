import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../auth/auth_service.dart';
import '../auth/form_validators.dart';
import '../theme/app_theme.dart';
import '../widgets/google_sign_in_button.dart';

// Pantalla de inicio de sesión con correo/contraseña, Google Sign-In y fondo animado de Santorini.
class SignIn extends StatefulWidget {
  const SignIn({
    super.key,
    this.authService,
    required this.onShowSignUp,
  });

  final AuthService? authService;
  final VoidCallback onShowSignUp;

  @override
  State<SignIn> createState() => _SignInState();
}

class _SignInState extends State<SignIn> with TickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  late final AuthService _auth;
  late final AnimationController _ambientController;
  late final AnimationController _entranceController;
  bool _busy = false;
  bool _obscure = true;
  String? _error;

  static const Color _nightBlue = Color(0xFF0B1324);
  static const Color _goldWarm = Color(0xFFC59B5F);
  static const Color _goldLabel = Color(0xFFB8924A);
  static const Color _inputBg = Color(0xFFF1F3F5);
  static const Color _footerGray = Color(0xFF94A3B8);

  @override
  void initState() {
    super.initState();
    _auth = widget.authService ?? FirebaseAuthService();
    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    )..repeat(reverse: true);
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..forward();
  }

  @override
  void dispose() {
    _ambientController.dispose();
    _entranceController.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Widget _staggered({
    required double start,
    required double end,
    required Widget child,
    double slideY = 18,
  }) {
    final curve = CurvedAnimation(
      parent: _entranceController,
      curve: Interval(start, end, curve: Curves.easeOutCubic),
    );
    return AnimatedBuilder(
      animation: curve,
      builder: (context, inner) {
        final v = curve.value;
        return Opacity(
          opacity: v,
          child: Transform.translate(
            offset: Offset(0, (1 - v) * slideY),
            child: inner,
          ),
        );
      },
      child: child,
    );
  }

  Future<void> _submit({bool withGoogle = false}) async {
    if (_busy || (!withGoogle && !_formKey.currentState!.validate())) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (withGoogle) {
        await _auth.signInWithGoogle();
      } else {
        await _auth.signIn(email: _email.text.trim(), password: _password.text);
      }
    } on AuthFailure catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'No se pudo iniciar sesión.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resetPassword() async {
    final emailError = validateEmail(_email.text);
    if (emailError != null) {
      setState(() => _error = emailError);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _auth.sendPasswordResetEmail(_email.text.trim());
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Si existe una cuenta con este correo, se envió un enlace para restablecer la contraseña.',
            ),
          ),
        );
      }
    } on AuthFailure catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'No se pudo enviar el correo de recuperación.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  InputDecoration _boutiqueDecoration({
    required String hint,
    required IconData icon,
    Widget? suffix,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFF6B7280), fontSize: 14.5),
      filled: true,
      fillColor: _inputBg,
      prefixIcon: Icon(icon, color: AppTheme.brandWine, size: 20),
      suffixIcon: suffix,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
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
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Colors.red.shade400, width: 1.2),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Colors.red.shade600, width: 1.4),
      ),
    );
  }

  Widget _buildHeroBackdrop({
    required BorderRadius borderRadius,
    required Widget child,
  }) {
    return ClipRRect(
      borderRadius: borderRadius,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _ambientController,
              builder: (context, inner) {
                final t = _ambientController.value;
                final scale = 1.0 + 0.06 * t;
                final dx = (t - 0.5) * 14;
                return Transform.translate(
                  offset: Offset(dx, 0),
                  child: Transform.scale(scale: scale, child: inner),
                );
              },
              child: Image.asset(
                'assets/images/login_bg.jpg',
                fit: BoxFit.cover,
              ),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.35),
                    const Color(0xFF3B0D11).withValues(alpha: 0.55),
                  ],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _ambientController,
              builder: (context, _) => CustomPaint(
                painter: _TwinklingStarsPainter(_ambientController.value),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }

  Widget _buildHeroCopy({double titleSize = 31, double maxWidth = 440}) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: _staggered(
        start: 0.0,
        end: 0.65,
        slideY: 16,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Encuentra tu\npróximo destino,',
              style: TextStyle(
                fontFamily: 'Georgia',
                fontFamilyFallback: const ['Playfair Display', 'serif'],
                fontSize: titleSize,
                fontWeight: FontWeight.w700,
                height: 1.12,
                color: Colors.white,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'en una sola app.',
              style: TextStyle(
                fontFamily: 'Georgia',
                fontFamilyFallback: const ['Playfair Display', 'serif'],
                fontSize: titleSize,
                fontWeight: FontWeight.w700,
                height: 1.12,
                color: _goldWarm,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Busca, reserva y gestiona tus estancias en tiempo real con ayuda de nuestro asistente.',
              style: TextStyle(
                fontSize: titleSize > 32 ? 15 : 13.5,
                height: 1.45,
                color: Colors.white.withValues(alpha: 0.88),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImmersiveHeader(double headerMinHeight) {
    return Container(
      width: double.infinity,
      constraints: BoxConstraints(minHeight: headerMinHeight),
      child: _buildHeroBackdrop(
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(32),
          bottomRight: Radius.circular(32),
        ),
        child: SafeArea(
          bottom: false,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 22, 28, 66),
              child: _buildHeroCopy(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBoutiqueLogo() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedBuilder(
          animation: _ambientController,
          builder: (context, child) {
            final pulse = math.sin(_ambientController.value * math.pi);
            return Transform.translate(
              offset: Offset(0, -pulse * 2.5),
              child: Transform.scale(
                scale: 1.0 + pulse * 0.025,
                child: child,
              ),
            );
          },
          child: SizedBox(
            width: 58,
            height: 70,
            child: CustomPaint(painter: _ArchEmblemPainter()),
          ),
        ),
        const SizedBox(width: 14),
        const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Estancias',
              style: TextStyle(
                fontFamily: 'Georgia',
                fontFamilyFallback: ['Playfair Display', 'serif'],
                fontSize: 22,
                fontWeight: FontWeight.w700,
                height: 1.05,
                color: Color(0xFF331418),
                letterSpacing: -0.3,
              ),
            ),
            Text(
              '& Hoteles',
              style: TextStyle(
                fontFamily: 'Georgia',
                fontFamilyFallback: ['Playfair Display', 'serif'],
                fontSize: 22,
                fontWeight: FontWeight.w700,
                height: 1.08,
                color: Color(0xFF331418),
                letterSpacing: -0.3,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildFooter() {
    return const Padding(
      padding: EdgeInsets.only(top: 16, bottom: 12),
      child: Text(
        '© 2026 Estancias & Hoteles',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: _footerGray,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _buildWideLayout() {
    return Row(
      children: [
        Expanded(
          flex: 11,
          child: SizedBox.expand(
            child: _buildHeroBackdrop(
              borderRadius: const BorderRadius.horizontal(
                right: Radius.circular(36),
              ),
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 48,
                    vertical: 40,
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _buildHeroCopy(titleSize: 38, maxWidth: 480),
                  ),
                ),
              ),
            ),
          ),
        ),
        Expanded(
          flex: 10,
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),
                child: _staggered(
                  start: 0.14,
                  end: 0.85,
                  slideY: 22,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [_buildLoginCard(), _buildFooter()],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surfaceSoft,
      body: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth >= 820) {
            return _buildWideLayout();
          }

          final headerMinHeight = (constraints.maxHeight * 0.40).clamp(
            245.0,
            400.0,
          );
          return SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    children: [
                      _buildImmersiveHeader(headerMinHeight),
                      Transform.translate(
                        offset: const Offset(0, -40),
                        child: _staggered(
                          start: 0.16,
                          end: 0.85,
                          slideY: 26,
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 440),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 22,
                                ),
                                child: _buildLoginCard(),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  _buildFooter(),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildLoginCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: _nightBlue.withValues(alpha: 0.12),
            blurRadius: 28,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Center(child: _buildBoutiqueLogo()),
                                const SizedBox(height: 22),
                                const Text(
                                  'BIENVENIDO DE VUELTA',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.5,
                                    color: _goldLabel,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'Iniciar sesión',
                                  style: TextStyle(
                                    fontFamily: 'Georgia',
                                    fontFamilyFallback: [
                                      'Playfair Display',
                                      'serif',
                                    ],
                                    fontSize: 26,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF1E1E1E),
                                    letterSpacing: -0.3,
                                  ),
                                ),
                                const SizedBox(height: 18),
                                TextFormField(
                                  controller: _email,
                                  enabled: !_busy,
                                  autofillHints: const [AutofillHints.email],
                                  keyboardType: TextInputType.emailAddress,
                                  textInputAction: TextInputAction.next,
                                  decoration: _boutiqueDecoration(
                                    hint: 'Escribe tu correo',
                                    icon: Icons.mail_outline,
                                  ),
                                  validator: validateEmail,
                                ),
                                const SizedBox(height: 14),
                                TextFormField(
                                  controller: _password,
                                  enabled: !_busy,
                                  autofillHints: const [AutofillHints.password],
                                  obscureText: _obscure,
                                  textInputAction: TextInputAction.done,
                                  decoration: _boutiqueDecoration(
                                    hint: 'Escribe tu contraseña',
                                    icon: Icons.lock_outline,
                                    suffix: IconButton(
                                      onPressed: () =>
                                          setState(() => _obscure = !_obscure),
                                      icon: AnimatedSwitcher(
                                        duration: const Duration(
                                          milliseconds: 180,
                                        ),
                                        transitionBuilder: (child, anim) =>
                                            ScaleTransition(
                                              scale: anim,
                                              child: child,
                                            ),
                                        child: Icon(
                                          _obscure
                                              ? Icons.visibility_outlined
                                              : Icons.visibility_off_outlined,
                                          key: ValueKey(_obscure),
                                          color: const Color(0xFF331418),
                                          size: 20,
                                        ),
                                      ),
                                    ),
                                  ),
                                  validator: validatePassword,
                                  onFieldSubmitted: (_) => _submit(),
                                ),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton(
                                    onPressed: _busy ? null : _resetPassword,
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                        vertical: 4,
                                      ),
                                    ),
                                    child: const Text(
                                      '¿Olvidaste tu contraseña?',
                                      style: TextStyle(
                                        color: Color(0xFF2B2B2B),
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ),
                                AnimatedSize(
                                  duration: const Duration(milliseconds: 220),
                                  curve: Curves.easeOut,
                                  child: _error == null
                                      ? const SizedBox.shrink()
                                      : Padding(
                                          padding: const EdgeInsets.only(
                                            top: 6,
                                          ),
                                          child: Container(
                                            padding: const EdgeInsets.all(12),
                                            decoration: BoxDecoration(
                                              color: Colors.red.shade50,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: Text(
                                              _error!,
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                color: Colors.red.shade700,
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ),
                                ),
                                const SizedBox(height: 10),
                                SizedBox(
                                  width: double.infinity,
                                  height: 52,
                                  child: FilledButton(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: AppTheme.brandWine,
                                      foregroundColor: Colors.white,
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
                                              strokeWidth: 2.2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : const Text(
                                            'Iniciar sesión',
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                  ),
                                ),
                                if (FirebaseAuthService.supportsGoogleSignIn) ...[
                                  const SizedBox(height: 12),
                                  GoogleSignInButton(
                                    onPressed: _busy
                                        ? null
                                        : () => _submit(withGoogle: true),
                                  ),
                                ],
                                const SizedBox(height: 18),
                                Wrap(
                                  alignment: WrapAlignment.center,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    const Text(
                                      '¿No tienes una cuenta? ',
                                      style: TextStyle(
                                        color: AppTheme.neutralGray,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                    GestureDetector(
                                      onTap: _busy ? null : widget.onShowSignUp,
                                      child: const Text(
                                        'Regístrate',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13.5,
                                          color: AppTheme.brandWine,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
      ),
    );
  }
}

class _TwinklingStarsPainter extends CustomPainter {
  const _TwinklingStarsPainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    const stars = [
      (0.10, 0.14, 0.0),
      (0.24, 0.08, 1.2),
      (0.42, 0.19, 2.4),
      (0.60, 0.09, 3.6),
      (0.84, 0.16, 4.8),
      (0.92, 0.28, 1.8),
      (0.16, 0.34, 3.1),
      (0.76, 0.32, 5.2),
    ];
    for (final s in stars) {
      final twinkle = 0.25 + 0.55 * (0.5 + 0.5 * math.sin(progress * math.pi * 4 + s.$3));
      final paint = Paint()..color = Colors.white.withValues(alpha: twinkle);
      canvas.drawCircle(
        Offset(size.width * s.$1, size.height * s.$2),
        1.4,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TwinklingStarsPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _ArchEmblemPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final outerPath = Path()
      ..moveTo(0, h)
      ..lineTo(0, w * 0.5)
      ..arcToPoint(
        Offset(w, w * 0.5),
        radius: Radius.circular(w * 0.5),
      )
      ..lineTo(w, h)
      ..close();

    // Marco exterior en vino y dorado
    canvas.drawPath(
      outerPath,
      Paint()..color = const Color(0xFFF6EFE7),
    );
    canvas.drawPath(
      outerPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..color = const Color(0xFF421016),
    );

    final innerRect = Rect.fromLTWH(5, 5, w - 10, h - 10);
    final innerW = innerRect.width;
    final innerPath = Path()
      ..moveTo(innerRect.left, innerRect.bottom)
      ..lineTo(innerRect.left, innerRect.top + innerW * 0.5)
      ..arcToPoint(
        Offset(innerRect.right, innerRect.top + innerW * 0.5),
        radius: Radius.circular(innerW * 0.5),
      )
      ..lineTo(innerRect.right, innerRect.bottom)
      ..close();

    canvas.save();
    canvas.clipPath(innerPath);

    // Sol dorado
    canvas.drawCircle(
      Offset(w * 0.63, h * 0.32),
      w * 0.085,
      Paint()..color = const Color(0xFFD4AF37),
    );

    // Montañas en vino y verde bosque
    final mountainBack = Path()
      ..moveTo(0, h * 0.62)
      ..lineTo(w * 0.34, h * 0.36)
      ..lineTo(w * 0.60, h * 0.54)
      ..lineTo(w * 0.80, h * 0.42)
      ..lineTo(w, h * 0.60)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(mountainBack, Paint()..color = const Color(0xFF501318));

    // Valle y camino/río
    final valley = Path()
      ..moveTo(0, h * 0.68)
      ..quadraticBezierTo(w * 0.5, h * 0.58, w, h * 0.66)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(valley, Paint()..color = const Color(0xFF2E544E));

    final river = Path()
      ..moveTo(w * 0.36, h)
      ..quadraticBezierTo(w * 0.66, h * 0.82, w * 0.45, h * 0.67)
      ..quadraticBezierTo(w * 0.78, h * 0.82, w * 0.60, h)
      ..close();
    canvas.drawPath(river, Paint()..color = const Color(0xFFF6EFE7));

    canvas.restore();

    canvas.drawPath(
      innerPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = const Color(0xFFB8924A),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
