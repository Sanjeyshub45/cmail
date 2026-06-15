import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;

    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
      case TargetPlatform.linux:
      case TargetPlatform.windows:
      case TargetPlatform.fuchsia:
        throw UnsupportedError(
          'Firebase options are not configured for this platform yet.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyBpWjtqh0HTwkUJTFcQSwHqQCMP1WoR710',
    appId: '1:1077988284391:web:9e22c8fb37779d786ecf42',
    messagingSenderId: '1077988284391',
    projectId: 'cmailonline',
    authDomain: 'cmailonline.firebaseapp.com',
    storageBucket: 'cmailonline.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyA5cfaBC1K33OC959JaGqtPn_9DYFbF37A',
    appId: '1:1077988284391:android:156ae82ba7c1bc9d6ecf42',
    messagingSenderId: '1077988284391',
    projectId: 'cmailonline',
    storageBucket: 'cmailonline.firebasestorage.app',
  );
}
