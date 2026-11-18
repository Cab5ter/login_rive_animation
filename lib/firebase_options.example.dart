import 'package:firebase_core/firebase_core.dart';

// Copia este archivo a firebase_options.dart y pega los valores de Firebase.
// También puedes proporcionarlos con --dart-define sin editar el archivo.
const FirebaseOptions firebaseOptions = FirebaseOptions(
  apiKey: String.fromEnvironment('FIREBASE_API_KEY'),
  appId: String.fromEnvironment('FIREBASE_APP_ID'),
  messagingSenderId: String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID'),
  projectId: String.fromEnvironment('FIREBASE_PROJECT_ID'),
);

bool get isFirebaseConfigured =>
    firebaseOptions.apiKey.isNotEmpty &&
    firebaseOptions.appId.isNotEmpty &&
    firebaseOptions.messagingSenderId.isNotEmpty &&
    firebaseOptions.projectId.isNotEmpty;
