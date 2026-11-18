# Login del osito + Firebase + Spring Boot

Implementación del [codelab de Flutter y Spring Boot](https://precious-crisp-3cf1f4.netlify.app/#2).

El formulario valida correo y contraseña, muestra un indicador de carga, autentica con Firebase, reproduce la celebración del osito y reemplaza el Login por la lista de productos de `GET /products`. La lista incluye categoría, stock y precio, así como estados de espera, lista vacía, errores, reintento, actualización y cierre de sesión.

## Firebase

La configuración local de Firebase se guarda en `lib/firebase_options.dart` y no se incluye en el repositorio. Sigue estos pasos al preparar otro equipo.

1. Habilita **Authentication → Correo electrónico/contraseña** en tu proyecto de Firebase y crea un usuario de prueba.
2. Si no existe `lib/firebase_options.dart`, copia `lib/firebase_options.example.dart` con ese nombre.
3. En `lib/firebase_options.dart`, sustituye cada `String.fromEnvironment(...)` por el valor entre comillas de `apiKey`, `appId`, `messagingSenderId` y `projectId` de tu app registrada en Firebase. Conserva el resto del archivo. El archivo local se ignora en Git.
4. Usa una contraseña de prueba que cumpla el Regex: 8 caracteres o más, mayúscula, minúscula, número y símbolo. El formulario comprueba el formato antes de consultar Firebase.

También puedes conservar `String.fromEnvironment` y proporcionar esos cuatro valores con `--dart-define=FIREBASE_API_KEY=...`, `FIREBASE_APP_ID`, `FIREBASE_MESSAGING_SENDER_ID` y `FIREBASE_PROJECT_ID` al ejecutar o compilar. No incluyas contraseñas de usuarios ni claves de cuentas de servicio en este archivo.

Si falta la configuración, el Login muestra un mensaje y no simula un acceso exitoso. Reinicia la app después de configurar Firebase.

Para Chrome usa la app Web registrada. Para Android/iOS utiliza los datos de la app correspondiente registrados en el mismo proyecto de Firebase, como indica la [configuración oficial de FlutterFire](https://firebase.google.com/docs/flutter/setup).

## Backend

Backend: [Cab5ter/market-backend-2026-3-b](https://github.com/Cab5ter/market-backend-2026-3-b).

- `server.port=8090` coincide con la guía.
- El controlador de productos acepta CORS desde `http://localhost:5000` y `http://127.0.0.1:5000`. Ejecuta Flutter Web con ese puerto fijo.
- El esquema de una base nueva se carga antes de la validación JPA; los tipos de teléfono, precios y campos de compra coinciden con las entidades Java.
- El backend necesita PostgreSQL y la base `marked-api`, según su configuración existente. Se conserva la configuración de acceso a la base.
- Comprueba `http://localhost:8090/products` antes de probar la app.

Para iniciar el backend con su configuración habitual, usa Java 25 y ejecuta `./gradlew bootRun` en su carpeta. PostgreSQL debe estar encendido y el esquema existente debe coincidir con las entidades.

## Ejecutar Flutter

```sh
flutter pub get
flutter run -d chrome --web-hostname localhost --web-port 5000
```

En Linux con Chromium, indica primero la ruta del navegador en esa terminal:

```sh
export CHROME_EXECUTABLE=/usr/bin/chromium
flutter run -d chrome --web-hostname localhost --web-port 5000
```

La URL predeterminada es `http://localhost:8090` en Web/iOS y `http://10.0.2.2:8090` en el emulador Android. Para un celular físico, usa la IP LAN de tu computadora:

```sh
flutter run --dart-define=API_BASE_URL=http://192.168.1.100:8090
```

Android tiene el permiso `INTERNET` y permite HTTP local para esta práctica. Si cambias el puerto de Flutter Web, actualiza los orígenes CORS del backend.

## Verificación

```sh
flutter analyze
flutter test
flutter build web
```

Las pruebas verifican el formato de entrada, bloqueo de envíos duplicados, carga, éxito/rechazo de autenticación, navegación, cierre de sesión, destrucción de pantallas durante solicitudes, el contrato JSON de Spring Boot y los estados de error/reintento de productos. En estas pruebas se sustituyen Firebase y HTTP por respuestas controladas; la animación Rive se comprueba ejecutando la app en el navegador.

El acceso real requiere los cuatro valores de Firebase y un usuario de Authentication. La inicialización de Firebase sigue la [documentación oficial](https://firebase.google.com/docs/flutter/setup) y el acceso usa [signInWithEmailAndPassword](https://firebase.google.com/docs/auth/flutter/password-auth).
