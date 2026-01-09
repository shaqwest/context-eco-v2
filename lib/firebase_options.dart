// lib/firebase_options.dart
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError('Web is not supported for this target.');
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        throw UnsupportedError('iOS is not supported for this target.');
      case TargetPlatform.macOS:
        throw UnsupportedError('macOS is not supported for this target.');
      case TargetPlatform.windows:
        throw UnsupportedError('Windows is not supported for this target.');
      case TargetPlatform.linux:
        throw UnsupportedError('Linux is not supported for this target.');
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this target.',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyDbApsobqAAUOudI5i32OAXGuaaQzGW-g4',
    authDomain: "context-app-hq.firebaseapp.com",
    projectId: "context-app-hq",
    storageBucket: "context-app-hq.firebasestorage.app",
    messagingSenderId: '967020247278',
    appId: '1:967020247278:web:30089575de022c244fdbff',
  );
}
