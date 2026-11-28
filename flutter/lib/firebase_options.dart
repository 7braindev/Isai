import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Firebase configuration options for ISAI (Project: isai-49b51).
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
      case TargetPlatform.windows:
      case TargetPlatform.linux:
        return web;
      default:
        return web;
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyAnLBzkBJ9Jxf1Xw-kDGNMCOIgfFbft4_0',
    authDomain: 'isai-49b51.firebaseapp.com',
    databaseURL: 'https://isai-49b51-default-rtdb.firebaseio.com',
    projectId: 'isai-49b51',
    storageBucket: 'isai-49b51.firebasestorage.app',
    messagingSenderId: '995240299930',
    appId: '1:995240299930:web:256270fbe743f52f1b7e23',
    measurementId: 'G-F2SX8LWGC0',
  );
}

