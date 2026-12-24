import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

/// The `ravnory` Firebase project. Desktop builds have no app registered and
/// fall back to on-device sign-in.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    if (defaultTargetPlatform == TargetPlatform.android) return android;
    if (defaultTargetPlatform == TargetPlatform.iOS) return ios;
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

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCT-wTwTpSd7Wfm0Se0wb8rjeDGcK8-ZAI',
    appId: '1:181235725575:android:bd7658da437417808101a2',
    messagingSenderId: '181235725575',
    projectId: 'ravnory',
    storageBucket: 'ravnory.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyB3aWZBM-ttHgXGilc-W2j2xv3oM6ARBqw',
    appId: '1:181235725575:ios:356b3dff9b86d6a58101a2',
    messagingSenderId: '181235725575',
    projectId: 'ravnory',
    storageBucket: 'ravnory.firebasestorage.app',
    iosBundleId: 'com.ravnory.reader',
  );
}
