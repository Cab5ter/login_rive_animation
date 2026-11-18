import 'package:flutter/material.dart';
import 'package:rive/rive.dart';

import 'dart:async'; //3.1 Importar el timer

import 'package:firebase_auth/firebase_auth.dart';

import '../services/auth_service.dart';
import '../services/products_service.dart';
import 'products_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    this.authService,
    this.productsService,
    this.initializationError,
    this.animation,
  });

  final AuthService? authService;
  final ProductsService? productsService;
  final String? initializationError;
  final Widget? animation;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  //Control para mostrar/ocultar contraseña
  bool _isObscure = true;

  //1.1 Crear el cerebro de la animación
  StateMachineController? _controller;

  //paso 1.2 SMI: StateMachineInput / Entrada de maquina de estado
  SMIBool? _isChecking;
  SMIBool? _isHandsUp;
  SMITrigger? _trigSuccess;
  SMITrigger? _trigFail;
  SMINumber? _numLook;

  //3.2 TImer para detener la mirada al dejar de escribir
  Timer? _typingDebounce;

  // 2.1 Crear variables para FocusNode
  final _emailFocusNode = FocusNode();
  final _passwordFocusNode = FocusNode();

  //4.1 Controller
  final emailCtrl = TextEditingController();
  final passCtrl = TextEditingController();

  //4.2 Errores para mostrar en la UI
  String? emailError;
  String? passError;

  //5.2 Estado de Firebase: bloquear nuevos envíos hasta terminar la navegación.
  bool _isLoading = false;
  bool _isSubmitting = false;
  String? _authError;

  // 4.3 Validadores
  bool isValidEmail(String email) {
    final re = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
    return re.hasMatch(email);
  }

  bool isValidPassword(String pass) {
    // mínimo 8, una mayúscula, una minúscula, un dígito y un especial
    final re = RegExp(
      r'^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)(?=.*[^A-Za-z0-9]).{8,}$',
    );
    return re.hasMatch(pass);
  }

  //5.3 Login asíncrono: el éxito depende de Firebase, después del Regex.
  Future<void> _onLogin() async {
    if (_isSubmitting) return;
    final email = emailCtrl.text.trim();
    // La contraseña se envía tal como fue escrita, sin quitar espacios.
    final pass = passCtrl.text;
    final emailTypedError = isValidEmail(email) ? null : 'Email inválido';
    final passwordTypedError = isValidPassword(pass)
        ? null
        : 'Usa 8 caracteres, mayúscula, minúscula, número y símbolo';
    setState(() {
      emailError = emailTypedError;
      passError = passwordTypedError;
      _authError = null;
    });

    FocusScope.of(context).unfocus();
    _typingDebounce?.cancel();
    _isChecking?.change(false);
    _isHandsUp?.change(false);
    _numLook?.value = 50.0;
    if (emailTypedError != null || passwordTypedError != null) {
      _trigFail?.fire();
      return;
    }

    //5.4 Mostrar el indicador y evitar solicitudes duplicadas.
    setState(() {
      _isLoading = true;
      _isSubmitting = true;
    });
    try {
      //5.5 Pausa didáctica del codelab para apreciar el loading.
      await Future<void>.delayed(const Duration(seconds: 2));
      if (!mounted) return;
      await (widget.authService ?? AuthService()).signIn(
        email: email,
        password: pass,
      );
      if (!mounted) return;
      //5.6 Dar tiempo a la celebración antes de reemplazar la pantalla.
      setState(() => _isLoading = false);
      _trigSuccess?.fire();
      await Future<void>.delayed(const Duration(seconds: 2));
      if (!mounted) return;
      //5.7 El Login se elimina de la pila al entrar a productos.
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => ProductsScreen(
            authService: widget.authService,
            productsService: widget.productsService,
          ),
        ),
      );
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      setState(
        () => _authError = switch (error.code) {
          'invalid-credential' ||
          'wrong-password' ||
          'user-not-found' => 'Correo o contraseña incorrectos.',
          'invalid-email' => 'El correo electrónico no es válido.',
          'user-disabled' => 'Esta cuenta está deshabilitada.',
          'too-many-requests' => 'Demasiados intentos. Espera un momento.',
          'network-request-failed' =>
            'No se pudo conectar. Revisa tu conexión.',
          'operation-not-allowed' =>
            'El acceso con correo y contraseña no está habilitado.',
          'not-initialized' =>
            widget.initializationError ??
                'Falta configurar Firebase para iniciar sesión.',
          _ => 'No se pudo iniciar sesión. Inténtalo de nuevo.',
        },
      );
      _trigFail?.fire();
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _authError = 'No se pudo iniciar sesión. Inténtalo de nuevo.',
      );
      _trigFail?.fire();
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isSubmitting = false;
        });
      }
    }
  }

  //2.2 Crear los listeners (oyentes/chismosos)

  @override
  void initState() {
    super.initState();
    _authError = widget.initializationError;
    _emailFocusNode.addListener(() {
      if (_emailFocusNode.hasFocus) {
        if (_isHandsUp != null) {
          //ojos sin cerrar
          _isHandsUp?.change(false);

          //3.3 Mirada neutral
          _numLook?.value = 50; //mirada neutral
        }
      }
    });
    _passwordFocusNode.addListener(() {
      //Manos arriba en password y detener el seguimiento del correo.
      if (_passwordFocusNode.hasFocus) {
        _typingDebounce?.cancel();
        _isChecking?.change(false);
      }
      _isHandsUp?.change(_passwordFocusNode.hasFocus);
    });
  }

  @override
  Widget build(BuildContext context) {
    //Obtener el tamaño de la pantalla del dispositivo
    final Size size = MediaQuery.of(context).size;

    return Scaffold(
      body: SingleChildScrollView(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              children: [
                SizedBox(
                  width: size.width,
                  height: 200,
                  child:
                      widget.animation ??
                      RiveAnimation.asset(
                        'assets/login-bear-animation.riv',
                        // El controlador se agrega una sola vez en onInit.
                        //1.3 Vincular la animacion
                        onInit: (artboard) {
                          _controller = StateMachineController.fromArtboard(
                            artboard,
                            'Login Machine',
                          );
                          //1.4 Verificar que inicio bien
                          if (_controller == null) return;

                          //Agregar el controlador al tablero
                          artboard.addController(_controller!);

                          //Vincular las variables
                          _isChecking = _controller!.findSMI('isChecking');
                          _isHandsUp = _controller!.findSMI('isHandsUp');
                          _trigSuccess = _controller!.findSMI('trigSuccess');
                          _trigFail = _controller!.findSMI('trigFail');
                          _numLook = _controller!.findSMI('numLook');
                        },
                      ),
                ),
                //Para separar
                const SizedBox(height: 10),
                if (_authError != null) ...[
                  Text(
                    _authError!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                //Email
                TextField(
                  enabled: !_isSubmitting,
                  autofillHints: const [AutofillHints.username],
                  textInputAction: TextInputAction.next,
                  onSubmitted: (_) => _passwordFocusNode.requestFocus(),
                  //4.8 Vincular el controller
                  controller: emailCtrl,
                  //2.3 asignar foco al campo de texto
                  focusNode: _emailFocusNode,

                  //1.5 Vincular a campos de texto
                  onChanged: (value) {
                    if (_isHandsUp != null) {
                      //no tapes los ojos
                      //_isHandsUp!.change(false); //Esto ya esta puesto arriba en 2.1
                    }

                    //si isCheking es null
                    if (_isChecking == null) return;

                    //Activar el modo chismoso
                    _isChecking!.change(true);

                    //3.4 Implementar numLook
                    //Ajustes del 0 al 100
                    //80 es medida de calibracion. clamp es el rango "(abrazadera)"
                    final look = (value.length / 50.0 * 100).clamp(0.0, 100.0);
                    _numLook?.value = look;

                    //3.5 Debounce: si  vuelve a teclar reinicia el contador
                    _typingDebounce
                        ?.cancel(); //cancelamos cualquier timer existente
                    //crear nuevo timer
                    _typingDebounce = Timer(const Duration(seconds: 3), () {
                      //si se cierra la pantalla (!mounted)
                      if (!mounted) return;
                      _isChecking?.change(false);
                    });
                  },

                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    //4.9 Mostrar el texto de error
                    errorText: emailError,
                    hintText: "Email",
                    prefixIcon: const Icon(Icons.email),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                SizedBox(height: 10),
                //Constraseña
                TextField(
                  enabled: !_isSubmitting,
                  autofillHints: const [AutofillHints.password],
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _onLogin(),
                  //4.8 Vincular el controller
                  controller: passCtrl,
                  //2.3 Asignar foco al campo de texto
                  focusNode: _passwordFocusNode,
                  onChanged: (value) {
                    //1.5 Vincular a campos de texto
                    if (_isChecking != null) {
                      //no tapes los ojos
                      //_isChecking!.change(false);
                    }

                    //si isCheking es null
                    if (_isHandsUp == null) return;

                    //Activar el modo chismoso
                    _isHandsUp!.change(true);
                  },
                  obscureText: _isObscure,
                  decoration: InputDecoration(
                    //4.9 Mostrar el texto de error
                    errorMaxLines: 3,
                    errorText: passError,
                    hintText: "Password",
                    prefixIcon: const Icon(Icons.lock),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _isObscure ? Icons.visibility : Icons.visibility_off,
                      ), // El icono se cierra aquí correctamente
                      onPressed: () {
                        // Para refrescar el icono
                        setState(() {
                          _isObscure = !_isObscure;
                        });
                      },
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                SizedBox(height: 10),
                SizedBox(
                  width: size.width,
                  child: const Text(
                    "Forgot password?",
                    textAlign: TextAlign.right,
                    style: TextStyle(decoration: TextDecoration.underline),
                  ),
                ),
                const SizedBox(height: 10),
                MaterialButton(
                  minWidth: size.width,
                  height: 50,
                  color: Colors.blueAccent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  onPressed: _isSubmitting ? null : _onLogin,
                  //5.9 Indicador visible mientras Firebase responde.
                  child: _isLoading
                      ? const SizedBox.square(
                          dimension: 24,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Text(
                          "Login",
                          style: TextStyle(color: Colors.white),
                        ),
                ),
                const SizedBox(height: 20),
                //No tienes cuenta? Creala
                SizedBox(
                  width: size.width,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text("Don't have an account?"),
                      TextButton(
                        onPressed: () {},
                        child: Text(
                          "Register",
                          style: TextStyle(
                            color: Colors.black,
                            decoration: TextDecoration.underline,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    //4.10 Liberaar controller
    emailCtrl.dispose();
    passCtrl.dispose();
    //paso 2.4 liberar recursos de los FocusNode
    _emailFocusNode.dispose();
    _passwordFocusNode.dispose();

    //3.5 Liberar Timer
    _typingDebounce?.cancel();
    _controller?.dispose();
    super.dispose();
  }
}
