import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:rive/rive.dart';

import '../services/auth_service.dart';
import '../services/codemx_service.dart';
import 'codemx_screen.dart';
import 'sign_up_screen.dart';
import 'reset_password_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.authService,
    required this.codeMxService,
    this.initializationError,
    this.animation,
  });
  final AuthService authService;
  final CodeMxService codeMxService;
  final String? initializationError;
  final Widget? animation;
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static const invalidCredentials =
      'Credenciales inválidas. Verifica tu correo y contraseña.';
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  StateMachineController? _controller;
  SMIBool? _isChecking;
  SMIBool? _isHandsUp;
  SMINumber? _numLook;
  SMITrigger? _trigSuccess;
  SMITrigger? _trigFail;
  Timer? _typingDebounce;
  bool _busy = false;
  bool _loading = false;
  bool _obscure = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _emailFocus.addListener(() {
      if (_emailFocus.hasFocus) {
        _isHandsUp?.change(false);
        _numLook?.value = 50;
      }
    });
    _passwordFocus.addListener(() {
      _typingDebounce?.cancel();
      _isChecking?.change(false);
      _isHandsUp?.change(_passwordFocus.hasFocus);
    });
  }

  Future<void> _login() async {
    if (_busy) return;
    // Login solo comprueba presencia; las reglas de complejidad pertenecen al registro.
    if (_email.text.trim().isEmpty || _password.text.isEmpty) {
      _finishInput();
      setState(() => _error = invalidCredentials);
      _trigFail?.fire();
      return;
    }
    await _authenticate(
      () => widget.authService.signIn(
        email: _email.text.trim(),
        password: _password.text,
      ),
    );
  }

  void _finishInput() {
    FocusScope.of(context).unfocus();
    _typingDebounce?.cancel();
    _isChecking?.change(false);
    _isHandsUp?.change(false);
  }

  Future<void> _authenticate(
    Future<String?> Function() getToken, {
    String Function(Object)? errorMessage,
  }) async {
    if (_busy) return;
    _finishInput();
    setState(() {
      _busy = true;
      _loading = true;
      _error = null;
    });
    try {
      final token = await getToken();
      if (!mounted || token == null) return;
      await widget.codeMxService.connect(token);
      if (!mounted) return;
      setState(() => _loading = false);
      _trigSuccess?.fire();
      await Future<void>.delayed(const Duration(milliseconds: 1600));
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => CodeMxScreen(
            authService: widget.authService,
            api: widget.codeMxService,
            loginAnimation: widget.animation,
          ),
        ),
      );
    } catch (error) {
      widget.codeMxService.clearSession();
      try {
        await widget.authService.signOut();
      } catch (_) {
        /* El acceso sigue bloqueado. */
      }
      if (!mounted) return;
      setState(() => _error = errorMessage?.call(error) ?? invalidCredentials);
      _trigFail?.fire();
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _loading = false;
        });
      }
    }
  }

  static String _gitHubErrorMessage(Object error) {
    return switch (error) {
      FirebaseAuthException(code: 'account-exists-with-different-credential') =>
        'Ya existe una cuenta con ese correo. Entra con tu método habitual.',
      FirebaseAuthException(code: 'github-email-required') => 'CodeMx necesita tu correo. Verifica tu correo principal en GitHub y autoriza el acceso.',
      FirebaseAuthException(code: 'operation-not-allowed') =>
        'El inicio de sesión con GitHub aún no está habilitado.',
      FirebaseAuthException(code: 'popup-blocked') =>
        'Permite las ventanas emergentes y vuelve a intentar con GitHub.',
      _ => 'No se pudo iniciar sesión con GitHub. Inténtalo de nuevo.',
    };
  }

  Future<void> _signUp() async {
    final email = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => SignUpScreen(authService: widget.authService),
      ),
    );
    if (!mounted || email == null) return;
    _email.text = email;
    _password.clear();
    setState(() => _error = null);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Cuenta creada. Ya puedes iniciar sesión en CodeMx.'),
      ),
    );
  }

  void _initRive(Artboard artboard) {
    _controller = StateMachineController.fromArtboard(
      artboard,
      'Login Machine',
    );
    if (_controller == null) return;
    artboard.addController(_controller!);
    _isChecking = _controller!.findSMI('isChecking');
    _isHandsUp = _controller!.findSMI('isHandsUp');
    _numLook = _controller!.findSMI('numLook');
    _trigSuccess = _controller!.findSMI('trigSuccess');
    _trigFail = _controller!.findSMI('trigFail');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: AutofillGroup(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'CodeMx',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  const Text(
                    'Tu siguiente reto empieza aquí',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: ColoredBox(
                      color: const Color(0xffe8f5ee),
                      child: SizedBox(
                        height: MediaQuery.sizeOf(context).height < 760
                            ? 140
                            : 190,
                        child:
                            widget.animation ??
                            RiveAnimation.asset(
                              'assets/login-bear-animation.riv',
                              onInit: _initRive,
                              fit: BoxFit.contain,
                            ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Inicia sesión para aprender y practicar',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  if (widget.initializationError != null) ...[
                    Text(
                      widget.initializationError!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (_error != null) ...[
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        _error!,
                        key: const Key('login-error'),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextField(
                    key: const Key('login-email'),
                    controller: _email,
                    focusNode: _emailFocus,
                    enabled: !_busy,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    autofillHints: const [AutofillHints.username],
                    textInputAction: TextInputAction.next,
                    onSubmitted: (_) => _passwordFocus.requestFocus(),
                    decoration: const InputDecoration(
                      labelText: 'Correo electrónico',
                      prefixIcon: Icon(Icons.alternate_email),
                    ),
                    onChanged: (value) {
                      _isChecking?.change(true);
                      _numLook?.value = (value.length / 50 * 100)
                          .clamp(0, 100)
                          .toDouble();
                      _typingDebounce?.cancel();
                      _typingDebounce = Timer(const Duration(seconds: 2), () {
                        if (mounted) _isChecking?.change(false);
                      });
                    },
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    key: const Key('login-password'),
                    controller: _password,
                    focusNode: _passwordFocus,
                    enabled: !_busy,
                    obscureText: _obscure,
                    enableSuggestions: false,
                    autocorrect: false,
                    autofillHints: const [AutofillHints.password],
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _login(),
                    decoration: InputDecoration(
                      labelText: 'Contraseña',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        tooltip: _obscure
                            ? 'Mostrar contraseña'
                            : 'Ocultar contraseña',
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
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _busy
                          ? null
                          : () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => ResetPasswordScreen(
                                  authService: widget.authService,
                                  initialEmail: _email.text.trim(),
                                ),
                              ),
                            ),
                      child: const Text('¿Olvidaste tu contraseña?'),
                    ),
                  ),
                  FilledButton(
                    key: const Key('login-submit'),
                    onPressed: _busy ? null : _login,
                    child: _loading
                        ? const SizedBox.square(
                            dimension: 24,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(_busy ? '¡Bienvenido!' : 'Entrar a CodeMx'),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _authenticate(
                            widget.authService.signInWithGoogle,
                          ),
                    icon: const Icon(Icons.account_circle_outlined),
                    label: const Text('Continuar con Google'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _authenticate(
                            widget.authService.signInWithGitHub,
                            errorMessage: _gitHubErrorMessage,
                          ),
                    icon: const Icon(Icons.code),
                    label: const Text('Continuar con GitHub'),
                  ),
                  TextButton(
                    onPressed: _busy ? null : _signUp,
                    child: const Text('Crear cuenta · Sign up'),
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
    _typingDebounce?.cancel();
    _email.dispose();
    _password.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    _controller?.dispose();
    super.dispose();
  }
}
