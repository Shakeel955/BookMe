import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

class FirebaseBootstrap {
  static const emulatorHost = String.fromEnvironment('FIREBASE_EMULATOR_HOST');
  static const functionsRegion = String.fromEnvironment(
    'FIREBASE_FUNCTIONS_REGION',
    defaultValue: 'asia-south1',
  );
  static const emulatorProject = 'demo-bookme';
  static bool isInitialized = false;
  static String? error;

  static Future<void> initialize() async {
    if (isInitialized) return;
    error = null;
    const projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
    const appId = String.fromEnvironment('FIREBASE_APP_ID');
    const apiKey = String.fromEnvironment('FIREBASE_API_KEY');
    const sender = String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
    const authDomain = String.fromEnvironment('FIREBASE_AUTH_DOMAIN');

    final useEmulators = emulatorHost.isNotEmpty;
    if (!useEmulators &&
        [projectId, appId, apiKey, sender].any((value) => value.isEmpty)) {
      error = 'BookMe needs a Firebase connection before you can sign in.';
      return;
    }
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: FirebaseOptions(
            projectId: useEmulators ? emulatorProject : projectId,
            appId: useEmulators ? '1:1234567890:android:1234567890' : appId,
            apiKey: useEmulators ? 'bookme-emulator-key' : apiKey,
            messagingSenderId: useEmulators ? '1234567890' : sender,
            authDomain: authDomain.isEmpty ? null : authDomain,
          ),
        );
      }
      if (useEmulators) {
        await FirebaseAuth.instance.useAuthEmulator(emulatorHost, 9099);
        FirebaseFirestore.instance.useFirestoreEmulator(emulatorHost, 8080);
      }
      isInitialized = true;
    } on Exception {
      error = 'BookMe could not connect to Firebase.';
    }
  }
}
