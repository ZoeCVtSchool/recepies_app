import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

class FirebaseConfig {
  static const apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const messagingSenderId = String.fromEnvironment(
    'FIREBASE_MESSAGING_SENDER_ID',
  );
  static const webAppId = String.fromEnvironment('FIREBASE_WEB_APP_ID');
  static const androidAppId = String.fromEnvironment('FIREBASE_ANDROID_APP_ID');
  static const authEmulatorHost = String.fromEnvironment(
    'FIREBASE_AUTH_EMULATOR_HOST',
  );
  static const firestoreEmulatorHost = String.fromEnvironment(
    'FIRESTORE_EMULATOR_HOST',
  );
  static const firestoreEmulatorPort = int.fromEnvironment(
    'FIRESTORE_EMULATOR_PORT',
    defaultValue: 8083,
  );
  static const useEmulators = bool.fromEnvironment('USE_FIREBASE_EMULATORS');

  static bool get isConfigured =>
      apiKey.isNotEmpty &&
      projectId.isNotEmpty &&
      messagingSenderId.isNotEmpty &&
      (kIsWeb ? webAppId.isNotEmpty : androidAppId.isNotEmpty);
}

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (!FirebaseConfig.isConfigured) {
      throw StateError('Configura las opciones de Firebase antes de iniciar.');
    }

    return FirebaseOptions(
      apiKey: FirebaseConfig.apiKey,
      appId: kIsWeb ? FirebaseConfig.webAppId : FirebaseConfig.androidAppId,
      messagingSenderId: FirebaseConfig.messagingSenderId,
      projectId: FirebaseConfig.projectId,
      authDomain: '${FirebaseConfig.projectId}.firebaseapp.com',
      storageBucket: '${FirebaseConfig.projectId}.firebasestorage.app',
    );
  }
}
