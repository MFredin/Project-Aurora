import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show kIsWeb;

/// The `ravnory` Firebase project. Only the web app is registered; other
/// platforms fall back to on-device sign-in until they are.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    throw UnsupportedError(
      'DefaultFirebaseOptions are not configured for this platform.',
    );
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyBn4tyK_Jg7kQBqFJOwxV-nx8dFAkAt98M',
    appId: '1:181235725575:web:8c6fdf62b1605ec78101a2',
    messagingSenderId: '181235725575',
    projectId: 'ravnory',
    authDomain: 'ravnory.firebaseapp.com',
    storageBucket: 'ravnory.firebasestorage.app',
  );
}
