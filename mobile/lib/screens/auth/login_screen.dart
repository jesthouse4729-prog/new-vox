import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/ui.dart';
import '../../providers/auth_provider.dart';
import '../home/home_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _identifier = TextEditingController();
  final _password = TextEditingController();
  final _username = TextEditingController();
  final _displayName = TextEditingController();
  final _signupPassword = TextEditingController();

  bool _mode = false; // false = login, true = sign up

  @override
  void dispose() {
    for (final c in [_identifier, _password, _username, _displayName, _signupPassword]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final auth = context.read<AuthProvider>();
    final ok = _mode
        ? await auth.register(
            username: _username.text.trim(),
            displayName: _displayName.text.trim(),
            password: _signupPassword.text,
          )
        : await auth.login(identifier: _identifier.text.trim(), password: _password.text);

    if (!mounted) return;
    if (ok) {
      _goHome();
    } else {
      Ui.snack(context, auth.error ?? 'Authentication failed', error: true);
    }
  }

  Future<void> _guest() async {
    final auth = context.read<AuthProvider>();
    final ok = await auth.continueAsGuest();
    if (!mounted) return;
    if (ok) {
      _goHome();
    } else {
      Ui.snack(context, auth.error ?? 'Could not continue as guest', error: true);
    }
  }

  void _goHome() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const HomeScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppTheme.bgGradient),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(Icons.graphic_eq_rounded, size: 60, color: AppTheme.accent),
                    const SizedBox(height: 14),
                    Text(
                      _mode ? 'Create your account' : 'Welcome back',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Join live voice rooms with people around the world',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppTheme.textSecondary),
                    ),
                    const SizedBox(height: 30),

                    if (_mode) ...[
                      TextFormField(
                        controller: _username,
                        textCapitalization: TextCapitalization.none,
                        decoration: const InputDecoration(hintText: 'Username (letters, numbers, _)'),
                        validator: (v) {
                          final t = (v ?? '').trim();
                          if (t.length < 3 || t.length > 24) return '3-24 characters';
                          if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(t)) return 'Invalid characters';
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _displayName,
                        decoration: const InputDecoration(hintText: 'Display name'),
                        validator: (v) => (v ?? '').trim().isEmpty ? 'Required' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _signupPassword,
                        obscureText: true,
                        decoration: const InputDecoration(hintText: 'Password (optional)'),
                        validator: (v) => (v != null && v.isNotEmpty && v.length < 6) ? 'Min 6 characters' : null,
                      ),
                    ] else ...[
                      TextFormField(
                        controller: _identifier,
                        decoration: const InputDecoration(hintText: 'Username, email or phone'),
                        validator: (v) => (v ?? '').trim().isEmpty ? 'Required' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _password,
                        obscureText: true,
                        decoration: const InputDecoration(hintText: 'Password'),
                        validator: (v) => (v ?? '').isEmpty ? 'Required' : null,
                        onFieldSubmitted: (_) => _submit(),
                      ),
                    ],

                    const SizedBox(height: 22),
                    ElevatedButton(
                      onPressed: auth.busy ? null : _submit,
                      child: auth.busy
                          ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : Text(_mode ? 'Sign up' : 'Log in'),
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: () => setState(() => _mode = !_mode),
                      child: Text(
                        _mode ? 'Already have an account? Log in' : 'New here? Create an account',
                        style: const TextStyle(color: AppTheme.accent),
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: auth.busy ? null : _guest,
                      icon: const Icon(Icons.explore_outlined),
                      label: const Text('Continue as guest'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                        foregroundColor: AppTheme.textSecondary,
                        side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                    ),
                    if (auth.error != null) ...[
                      const SizedBox(height: 16),
                      Text(auth.error!, textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.danger)),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
