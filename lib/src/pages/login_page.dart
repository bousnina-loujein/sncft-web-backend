import 'dart:html' as html;
import 'dart:ui' as ui show ImageFilter;

import 'package:flutter/material.dart';
import 'package:get_storage/get_storage.dart';

import '../services/auth_service.dart';
import '../app_shell.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> with SingleTickerProviderStateMixin {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  bool _busy = false;
  String? _error;

  late final AnimationController _controller =
      AnimationController(vsync: this, duration: const Duration(seconds: 10))..repeat(reverse: true);
  late final Animation<double> _floatA =
      Tween<double>(begin: -40, end: 40).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  late final Animation<double> _floatB =
      Tween<double>(begin: 30, end: -30).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

  @override
  void dispose() {
    _controller.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final token = await AuthService.I.login(
        email: _email.text.trim(),
        password: _password.text,
      );

      await GetStorage().write('jwt', token);
      html.window.localStorage['jwt'] = token;

      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const AppShell()),
        (_) => false,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
      // ===== Background gradient =====
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  scheme.primary.withOpacity(.12),
                  scheme.secondary.withOpacity(.10),
                  scheme.surfaceVariant.withOpacity(.12),
                ],
              ),
            ),
          ),

      // ===== Animated soft blobs =====
          AnimatedBuilder(
            animation: _controller,
            builder: (_, __) => Stack(
              children: [
                Positioned(
                  top: 120 + _floatA.value,
                  left: 80,
                  child: _Blob(color: scheme.primary, size: 180),
                ),
                Positioned(
                  bottom: 140 + _floatB.value,
                  right: 120,
                  child: _Blob(color: scheme.tertiary, size: 220),
                ),
              ],
            ),
          ),

      // ===== Centered glass card =====
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: _GlassCard(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Form(
                    key: _form,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: scheme.primary.withOpacity(.15),
                                shape: BoxShape.circle,
                                border: Border.all(color: scheme.primary.withOpacity(.25)),
                              ),
                              child: Icon(Icons.train_rounded, color: scheme.primary, size: 26),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              'SNCFT Admin',
                              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Sign in to continue',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                        ),
                        const SizedBox(height: 22),

                        // Email
                        TextFormField(
                          controller: _email,
                          decoration: const InputDecoration(
                            labelText: 'Email',
                            prefixIcon: Icon(Icons.mail_outline),
                            hintText: 'you@company.tn',
                          ),
                          keyboardType: TextInputType.emailAddress,
                          validator: (v) {
                            if (v == null || v.isEmpty) return 'Email is required';
                            final ok = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim());
                            return ok ? null : 'Enter a valid email';
                          },
                        ),
                        const SizedBox(height: 14),

                        // Password
                        TextFormField(
                          controller: _password,
                          decoration: const InputDecoration(
                            labelText: 'Password',
                            prefixIcon: Icon(Icons.lock_outline),
                          ),
                          obscureText: true,
                          validator: (v) => (v == null || v.isEmpty) ? 'Password is required' : null,
                          onFieldSubmitted: (_) => _busy ? null : _submit(),
                        ),

                        const SizedBox(height: 10),

                        if (_error != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Text(
                              _error!,
                              textAlign: TextAlign.center,
                              style: TextStyle(color: scheme.error),
                            ),
                          ),

                        const SizedBox(height: 6),

                        // Sign in button
                        FilledButton.icon(
                          onPressed: _busy ? null : _submit,
                          icon: _busy
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.login_rounded),
                          label: const Padding(
                            padding: EdgeInsets.symmetric(vertical: 10),
                            child: Text('Sign in'),
                          ),
                        ),

                        const SizedBox(height: 8),

                        // Small footnote
                        Text(
                          'Protected area – authorized staff only.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Soft animated colored circle with blur aura
class _Blob extends StatelessWidget {
  final Color color;
  final double size;
  const _Blob({required this.color, required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        // inner glow
        boxShadow: [
          BoxShadow(color: color.withOpacity(.25), blurRadius: 60, spreadRadius: 20),
        ],
        gradient: RadialGradient(
          colors: [color.withOpacity(.55), color.withOpacity(.15)],
        ),
      ),
    );
  }
}

/// Reusable glassmorphism card
class _GlassCard extends StatelessWidget {
  final Widget child;
  const _GlassCard({required this.child});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.surface.withOpacity(.6),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: scheme.outlineVariant.withOpacity(.5)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(.05),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}
