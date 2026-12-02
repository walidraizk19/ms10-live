import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Firebase options for the MS10 Live project (project id ms10-live).
/// These values are client configuration, not secrets.
class Ms10FirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        return android;
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyAKt9mJCGG29IWR1NXNCJEX5ikKBhvBjv4',
    appId: '1:209026837203:android:9311a3187d5e60fcda4226',
    messagingSenderId: '209026837203',
    projectId: 'ms10-live',
    storageBucket: 'ms10-live.firebasestorage.app',
  );

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyAKt9mJCGG29IWR1NXNCJEX5ikKBhvBjv4',
    appId: '1:209026837203:web:bef94337fb04d7cdda4226',
    messagingSenderId: '209026837203',
    projectId: 'ms10-live',
    authDomain: 'ms10-live.firebaseapp.com',
    storageBucket: 'ms10-live.firebasestorage.app',
  );
}
