# CodeMx móvil · Flutter + Rive + Firebase

La aplicación inicia con el login animado del osito. Después de autenticar en
Firebase, intercambia su ID token con **CodeMx Spring Boot** y entra al catálogo
nativo de retos, cursos y ranking. La conexión al antiguo catálogo de productos
fue retirada.

Implementa el ciclo de cuenta de
[Hito 1](https://proyecto-integrador-font-mobile-26-3.netlify.app/#hito-1):
login con error global, registro institucional, recuperación de contraseña y
cierre de sesión. La interfaz usa la temática educativa de CodeMx. Hay 13 retos
sembrados en su backend. En el Hito 2, la dificultad y los puntos acompañan las
portadas del catálogo. La app incorpora CRUD, búsqueda, filtro por dificultad,
perfil de Firebase e inicio de sesión con Google y GitHub. Consulta
[la guía del Hito 2](https://proyecto-integrador-font-mobile-26-3.netlify.app/#hito-2)
y el paso a paso de Firebase, Supabase y la entrega en
`../../../CodeMX-/docs/HITO-2-MOVIL.md`.

## Firebase

Habilita Authentication → Correo electrónico/contraseña. Conserva tu archivo
local `lib/firebase_options.dart`, que se ignora en Git, o copia
`lib/firebase_options.example.dart` y configura los cuatro valores con las opciones
de la app Firebase registrada para Android/iOS/Web. Puedes usar los parámetros
`--dart-define=FIREBASE_API_KEY=...`, `FIREBASE_APP_ID`,
`FIREBASE_MESSAGING_SENDER_ID` y `FIREBASE_PROJECT_ID` si conservas el ejemplo.
Para Web, el ejemplo usa `<proyecto>.firebaseapp.com` como dominio de
autenticación. Puedes definir `FIREBASE_AUTH_DOMAIN` si usas un dominio diferente.

No guardes cuentas de servicio ni contraseñas en el código. La configuración
existente local se conserva. En el backend configura el mismo proyecto con
`CODEMX_FIREBASE_PROJECT_ID` (predeterminado local: `flutter-spring-test`).

Registro acepta exclusivamente `@tecdesoftware.edu.mx`, una contraseña de mínimo
8 caracteres con mayúscula, minúscula, número y símbolo, y su confirmación.
Después de crear la cuenta vuelve al login. El login no aplica esa regla a las
contraseñas existentes y usa un único mensaje de error.

Recuperación envía una solicitud real a Firebase. Comprueba el buzón, incluida la
carpeta de spam; la app no puede confirmar que el correo se recibió.

### Activar el inicio de sesión con GitHub

1. Registra una [OAuth App en GitHub](https://github.com/settings/applications/new).
   Usa **CodeMx** como nombre y
   `https://proyecto-integrador-font-mobile-26-3.netlify.app/` como **Homepage URL**.
   Para **Authorization callback URL**, pega
   `https://flutter-spring-test.firebaseapp.com/__/auth/handler`, la URL que muestra
   Firebase. Pulsa **Register application**.
2. Copia el **Client ID** y pulsa **Generate a new client secret** en GitHub.
3. En [Firebase Authentication](https://console.firebase.google.com/project/flutter-spring-test/authentication/providers),
   abre **Método de acceso → GitHub**, habilítalo, pega ambos valores y pulsa
   **Guardar**. Guarda el secreto solo en Firebase.
4. Abre CodeMx con el backend activo y toca **Continuar con GitHub**. GitHub
   solicitará acceso de lectura a tu correo, necesario para la cuenta de CodeMx.

Si pruebas en Android, verifica que Firebase tenga la huella SHA-1 del APK que
ejecutas. Puedes obtenerla con `cd android && ./gradlew :app:signingReport`.
Para Web, agrega el dominio donde abres CodeMx en **Authentication →
Configuración → Dominios autorizados** si aún no aparece. Para una prueba local
usa `localhost`.

Para iOS, usa las opciones de la app iOS registrada en Firebase y añade su
`GoogleService-Info.plist` al target **Runner**. En el archivo local
`ios/Flutter/GoogleSignIn.local.xcconfig`, define
`FIREBASE_IOS_ENCODED_APP_ID` con el **Encoded App ID** de esa app iOS que
muestra Firebase en **Configuración del proyecto → General**.

## Iniciar CodeMx y Flutter

El backend está en `../../../CodeMX-/backend-java`, desde esta carpeta. Requiere
Java 25 o posterior, Maven y PostgreSQL con `codemx_spring` según su configuración.

```sh
cd ../../../CodeMX-/backend-java
mvn spring-boot:run
```

Desde esta carpeta Flutter:

```sh
flutter pub get
python3 tool/prepare_android.py
flutter run -d emulator-5554
```

En VS Code selecciona **Flutter: emulador Android** y pulsa F5. La tarea abre
`Contador_Leonardo` y espera a que Android esté listo antes de instalar la app.
La compilación Android de depuración usa Skia para evitar el cierre del emulador
en Linux asociado con Impeller. [Incidencia de Flutter](https://github.com/flutter/flutter/issues/192736).
CodeMx usa el puerto **8080**: Android Emulator se conecta con
`http://10.0.2.2:8080`, Web/iOS con `http://localhost:8080`.

Para un celular físico usa la IP LAN de la computadora:

```sh
flutter run --dart-define=CODEMX_API_BASE_URL=http://192.168.1.100:8080
```

Android tiene permiso de Internet y HTTP local para desarrollo. La API debe estar
encendida y accesible desde el dispositivo. El login solo entra cuando Firebase
y el intercambio de sesión con CodeMx tienen éxito. El token CodeMx queda en
memoria y se borra al salir; cada apertura comienza en el osito.

Para diagnóstico web:

```sh
CHROME_EXECUTABLE=/usr/bin/chromium flutter run -d chrome --web-hostname localhost --web-port 5000
```

## Verificación y evidencia

```sh
flutter analyze
flutter test
flutter build apk --debug
```

Las pruebas de widgets/HTTP usan dobles para Firebase y la API. Rive y la conexión
real se prueban en Android con `integration_test/hito1_live_test.dart`.

La prueba en vivo crea una cuenta real y solicita un correo de recuperación: usa
solo una dirección autorizada. Guarda `TEST_EMAIL`, `TEST_PASSWORD` y
`TEST_CREATE_ACCOUNT` en un JSON privado fuera del repositorio. Para una cuenta ya
creada, usa `TEST_CREATE_ACCOUNT: "false"`.

```sh
flutter drive --driver=test_driver/integration_test.dart \
  --target=integration_test/hito1_live_test.dart -d emulator-5554 \
  --dart-define-from-file=/ruta/privada/hito1.json
```

Activa `TEST_SCREENSHOTS: "true"` en el JSON privado para guardar capturas en `build/evidence/hito1`. Si el capturador integrado bloquea el emulador, usa las capturas nativas de Android y conserva ese parámetro en `false`. El APK se genera en
`build/app/outputs/flutter-apk/app-debug.apk`. Para el Hito 1, comprueba el correo
recibido y prepara las evidencias en móvil. La guía del Hito 1 pide tres commits
en tres días diferentes.

La documentación detallada está en `../../../CodeMX-/docs/HITO-1-MOVIL.md`.

## Puntos extra del Hito 2

- **Tutor de Python.** Abre **Tutor** desde CodeMx y toca **Dame un problema**.
  Comparte tu intento y pide una explicación o pista. Si abres **Consultar al
  tutor** desde un reto, se incluye el enunciado público y puedes adjuntar tu
  código. Spring Boot llama a [Gemini](https://aistudio.google.com/docs/api-key).
  Configura `CODEMX_GEMINI_API_KEY` en el entorno de Spring Boot y reinícialo.
  El modelo se puede cambiar con `CODEMX_GEMINI_MODELO`. La clave se guarda en
  el servidor y la conversación activa envía los últimos cinco turnos al modelo.
- **Escáner de código.** Usa la cámara o elige una foto de la galería. ML Kit
  reconoce el texto en el teléfono y el editor estima la sangría a partir de la
  posición de las líneas. Revisa la transcripción antes de insertarla en el
  editor de un reto o adjuntarla al tutor. La foto se queda en el dispositivo.
- **Ruta de Python.** En **Cursos**, el módulo pendiente y su siguiente lección
  aparecen destacados. El progreso pertenece a tu cuenta de CodeMx. La
  celebración con Lottie aparece al completar una lección de teoría o cuando
  el evaluador acepta tu código.

En iOS, añade `LatinOCRResources.bundle` a la fase **Copy Bundle Resources**
de **Runner** siguiendo la [configuración de Swift Package Manager de ML Kit](https://pub.dev/packages/google_mlkit_text_recognition#swift-package-manager-setup).
