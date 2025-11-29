// This file contains your Firebase configuration
// You can generate it automatically or copy from our template

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyBXIzxiggv4ts_RiNf9UImPyA9y4r04u84',
    appId: '1:673689020207:web:your-web-app-id',
    messagingSenderId: '673689020207',
    projectId: 'food-science-app-9c60f',
    authDomain: 'food-science-app-9c60f.firebaseapp.com',
    storageBucket: 'food-science-app-9c60f.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyBXIzxiggv4ts_RiNf9UImPyA9y4r04u84',
    appId: '1:673689020207:android:a6cd9571babd19aaf2a3da',
    messagingSenderId: '673689020207',
    projectId: 'food-science-app-9c60f',
    storageBucket: 'food-science-app-9c60f.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyDs6HWCAJ7em_RJ1t14ZHBLYqVsiwVZxgM',
    appId: '1:673689020207:ios:54e22fcd92bbb00af2a3da',
    messagingSenderId: '673689020207',
    projectId: 'food-science-app-9c60f',
    storageBucket: 'food-science-app-9c60f.firebasestorage.app',
    iosBundleId: 'com.foodscience.app',
  );
}