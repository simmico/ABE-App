import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Firebase configuration options for `abe-beauty-sa-6cc5a`.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
      case TargetPlatform.windows:
      case TargetPlatform.linux:
        return web;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyA1JLonTO4MWUXMlaK18BUZyrGBRubynMA',
    appId: '1:168662738371:web:fa630c2f563d991b948976',
    messagingSenderId: '168662738371',
    projectId: 'abe-beauty-sa-6cc5a',
    authDomain: 'abe-beauty-sa-6cc5a.firebaseapp.com',
    storageBucket: 'abe-beauty-sa-6cc5a.firebasestorage.app',
    measurementId: 'G-NDJ94G4QMN',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyA6P_B5ZMgVs7b4TkbSuQ0ST0VoqTVgnKQ',
    appId: '1:168662738371:android:df4793894d49f01d948976',
    messagingSenderId: '168662738371',
    projectId: 'abe-beauty-sa-6cc5a',
    storageBucket: 'abe-beauty-sa-6cc5a.firebasestorage.app',
  );
}
