import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/theme.dart';
import '../../providers/auth_provider.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).signIn(
            _emailCtrl.text.trim(),
            _passCtrl.text,
          );
      final rol = await ref.read(authRepositoryProvider).getRol();
      if (!mounted) return;
      if (rol == 'admin' || rol == 'super_admin') {
        context.go('/dashboard');
      } else {
        await ref.read(authRepositoryProvider).signOut();
        setState(() => _error = 'Acceso solo para administradores.');
      }
    } catch (_) {
      setState(() => _error = 'Credenciales incorrectas. Intenta de nuevo.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.sizeOf(context).width >= 768;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (isDesktop) {
      return Scaffold(
        body: Row(
          children: [
            Expanded(flex: 11, child: _BrandPanel(isDark: isDark)),
            Expanded(flex: 10, child: _FormPanel(
              formKey: _formKey,
              emailCtrl: _emailCtrl,
              passCtrl: _passCtrl,
              loading: _loading,
              error: _error,
              onSubmit: _submit,
            )),
          ],
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
          child: Column(
            children: [
              _LogoMark(isDark: isDark),
              const SizedBox(height: 32),
              _LoginForm(
                formKey: _formKey,
                emailCtrl: _emailCtrl,
                passCtrl: _passCtrl,
                loading: _loading,
                error: _error,
                onSubmit: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Brand panel (left, desktop) ───────────────────────────────────────────────

class _BrandPanel extends StatelessWidget {
  final bool isDark;
  const _BrandPanel({required this.isDark});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final textDim = isDark ? OlympoColors.darkTextDim : OlympoColors.lightTextDim;
    final ink = isDark ? OlympoColors.accentInkD : OlympoColors.accentInkL;
    final surface2 =
        isDark ? OlympoColors.darkSurface2 : OlympoColors.lightSurface2;

    return Stack(
      fit: StackFit.expand,
      children: [
        // Gradient background
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [surface2, cs.surface],
              stops: const [0.0, 0.7],
            ),
          ),
        ),
        // Radial glow
        Positioned(
          right: -90,
          top: -60,
          child: Container(
            width: 340,
            height: 340,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  OlympoColors.accent.withValues(alpha: .16),
                  Colors.transparent,
                ],
                stops: const [0, .65],
              ),
            ),
          ),
        ),
        // Content
        Padding(
          padding: const EdgeInsets.all(48),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Logo mark
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: OlympoColors.accent,
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: Text('Ω',
                    style: GoogleFonts.archivo(
                        fontWeight: FontWeight.w800,
                        fontSize: 26,
                        color: ink)),
              ),
              const SizedBox(height: 20),
              Text('OLYMPO',
                  style: GoogleFonts.archivo(
                      fontWeight: FontWeight.w800,
                      fontSize: 28,
                      letterSpacing: .2,
                      color: cs.onSurface)),
              const SizedBox(height: 4),
              Text('GESTOR DE MIEMBROS',
                  style: GoogleFonts.jetBrainsMono(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: .12,
                      color: textDim)),
              const SizedBox(height: 32),
              Text('Donde la disciplina\nse mide.',
                  style: GoogleFonts.archivo(
                      fontWeight: FontWeight.w600,
                      fontSize: 22,
                      height: 1.35,
                      color: cs.onSurface.withValues(alpha: .85))),
              const SizedBox(height: 40),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: const [
                  _Tag('Membresías'),
                  _Tag('Pagos'),
                  _Tag('Aforo'),
                  _Tag('Vencimientos'),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Tag extends StatelessWidget {
  final String label;
  const _Tag(this.label);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        border: Border.all(color: cs.outline),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(label,
          style: GoogleFonts.jetBrainsMono(
              fontSize: 11,
              color: cs.onSurfaceVariant,
              fontWeight: FontWeight.w500)),
    );
  }
}

// ── Form panel (right, desktop) ───────────────────────────────────────────────

class _FormPanel extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final TextEditingController emailCtrl;
  final TextEditingController passCtrl;
  final bool loading;
  final String? error;
  final VoidCallback onSubmit;

  const _FormPanel({
    required this.formKey,
    required this.emailCtrl,
    required this.passCtrl,
    required this.loading,
    required this.error,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      color: cs.surface,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(48),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Bienvenido',
                    style: GoogleFonts.archivo(
                        fontWeight: FontWeight.w800,
                        fontSize: 28,
                        letterSpacing: -.01,
                        color: cs.onSurface)),
                const SizedBox(height: 6),
                Text('Ingresa con tu cuenta de administrador.',
                    style: GoogleFonts.hankenGrotesk(
                        fontSize: 15, color: cs.onSurfaceVariant)),
                const SizedBox(height: 28),
                _LoginForm(
                  formKey: formKey,
                  emailCtrl: emailCtrl,
                  passCtrl: passCtrl,
                  loading: loading,
                  error: error,
                  onSubmit: onSubmit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Logo mark (mobile) ────────────────────────────────────────────────────────

class _LogoMark extends StatelessWidget {
  final bool isDark;
  const _LogoMark({required this.isDark});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ink = isDark ? OlympoColors.accentInkD : OlympoColors.accentInkL;
    return Column(
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: OlympoColors.accent,
            borderRadius: BorderRadius.circular(14),
          ),
          alignment: Alignment.center,
          child: Text('Ω',
              style: GoogleFonts.archivo(
                  fontWeight: FontWeight.w800, fontSize: 28, color: ink)),
        ),
        const SizedBox(height: 14),
        Text('OLYMPO',
            style: GoogleFonts.archivo(
                fontWeight: FontWeight.w800,
                fontSize: 22,
                letterSpacing: .2,
                color: cs.onSurface)),
      ],
    );
  }
}

// ── Shared login form ─────────────────────────────────────────────────────────

class _LoginForm extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final TextEditingController emailCtrl;
  final TextEditingController passCtrl;
  final bool loading;
  final String? error;
  final VoidCallback onSubmit;

  const _LoginForm({
    required this.formKey,
    required this.emailCtrl,
    required this.passCtrl,
    required this.loading,
    required this.error,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    return Form(
      key: formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _FieldLabel('Correo electrónico'),
          const SizedBox(height: 6),
          TextFormField(
            controller: emailCtrl,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              hintText: 'tu@correo.com',
            ),
            validator: (v) =>
                (v == null || v.isEmpty) ? 'Campo requerido' : null,
          ),
          const SizedBox(height: 16),
          _FieldLabel('Contraseña'),
          const SizedBox(height: 6),
          TextFormField(
            controller: passCtrl,
            obscureText: true,
            decoration: const InputDecoration(
              hintText: '••••••••',
            ),
            validator: (v) =>
                (v == null || v.isEmpty) ? 'Campo requerido' : null,
            onFieldSubmitted: (_) => onSubmit(),
          ),
          if (error != null) ...[
            const SizedBox(height: 14),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: .08),
                borderRadius: BorderRadius.circular(OlympoRadius.card),
                border: Border.all(color: Colors.red.withValues(alpha: .3)),
              ),
              child: Text(error!,
                  style: const TextStyle(color: Colors.red, fontSize: 13)),
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: loading ? null : onSubmit,
            child: loading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : const Text('Ingresar'),
          ),
        ],
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  final String text;
  const _FieldLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(text,
        style: GoogleFonts.hankenGrotesk(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Theme.of(context).colorScheme.onSurface));
  }
}
