import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/auth_service.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key, required this.authService});
  final AuthService authService;
  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  bool _obscure = true;
  String? _error;

  Future<void> _register() async {
    if (_busy || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final email = _email.text.trim().toLowerCase();
      await widget.authService.register(email: email, password: _password.text);
      if (mounted) Navigator.of(context).pop(email);
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        setState(
          () => _error = switch (e.code) {
            'email-already-in-use' => 'Este correo ya tiene una cuenta. Inicia sesión o recupera tu contraseña.',
            'weak-password' =>
              'Firebase rechazó la contraseña. Revisa las reglas indicadas.',
            'invalid-email' => 'Escribe un correo institucional válido.',
            'network-request-failed' =>
              'Revisa tu conexión e inténtalo de nuevo.',
            _ => 'No se pudo crear la cuenta. Inténtalo de nuevo.',
          },
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'No se pudo crear la cuenta. Inténtalo de nuevo.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      appBar: AppBar(title: const Text('Crear cuenta')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(
                    Icons.school_outlined,
                    size: 48,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Aprende con CodeMx',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Usa tu correo institucional con terminación @tecdesoftware.edu.mx.',
                  ),
                  const SizedBox(height: 24),
                  TextFormField(
                    key: const Key('signup-email'),
                    controller: _email,
                    enabled: !_busy,
                    autocorrect: false,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Correo institucional',
                      errorMaxLines: 3,
                    ),
                    validator: (v) =>
                        RegExp(r'^[^\s@]+@tecdesoftware\.edu\.mx$')
                            .hasMatch((v ?? '').trim().toLowerCase())
                        ? null
                        : 'Usa un correo válido @tecdesoftware.edu.mx.',
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Tu contraseña debe tener al menos 8 caracteres, una mayúscula, una minúscula, un número y un símbolo.',
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const Key('signup-password'),
                    controller: _password,
                    enabled: !_busy,
                    obscureText: _obscure,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: InputDecoration(
                      labelText: 'Contraseña',
                      errorMaxLines: 3,
                      suffixIcon: IconButton(
                        tooltip: 'Mostrar u ocultar contraseña',
                        onPressed: _busy
                            ? null
                            : () => setState(() => _obscure = !_obscure),
                        icon: Icon(
                          _obscure
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                    validator: (v) =>
                        RegExp(
                          r'^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)(?=.*[^A-Za-z0-9]).{8,}$',
                        ).hasMatch(v ?? '')
                        ? null
                        : 'Incluye 8 caracteres, mayúscula, minúscula, número y símbolo.',
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    key: const Key('signup-confirm'),
                    controller: _confirm,
                    enabled: !_busy,
                    obscureText: _obscure,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: const InputDecoration(
                      labelText: 'Confirmar contraseña',
                    ),
                    validator: (v) =>
                        v != null && v.isNotEmpty && v == _password.text
                        ? null
                        : 'Las contraseñas deben coincidir.',
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _busy ? null : _register,
                    child: _busy
                        ? const SizedBox.square(
                            dimension: 24,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Crear mi cuenta'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }
}
