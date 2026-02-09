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
      case TargetPlatform.macOS:
        return macos;
      case TargetPlatform.windows:
        return windows;
      case TargetPlatform.linux:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for linux - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  // ====== YOUR FIREBASE CONFIGURATION ======

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: "AIzaSyCidOnOOaDdGCmGxLd0Q6E6R22Vncg_sZo",
    appId: "1:449203681360:web:d860c9e4b13ad3b0857955",
    messagingSenderId: "449203681360",
    projectId: "expense-app-tracker-24835",
    authDomain: "expense-app-tracker-24835.firebaseapp.com",
    storageBucket: "expense-app-tracker-24835.firebasestorage.app",
  );

  // For Android/iOS, use the same values or get platform-specific ones
  static const FirebaseOptions android = FirebaseOptions(
    apiKey: "AIzaSyCidOnOOaDdGCmGxLd0Q6E6R22Vncg_sZo",
    appId: "1:449203681360:android:d860c9e4b13ad3b0857955",
    messagingSenderId: "449203681360",
    projectId: "expense-app-tracker-24835",
    storageBucket: "expense-app-tracker-24835.firebasestorage.app",
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: "AIzaSyCidOnOOaDdGCmGxLd0Q6E6R22Vncg_sZo",
    appId: "1:449203681360:ios:d860c9e4b13ad3b0857955",
    messagingSenderId: "449203681360",
    projectId: "expense-app-tracker-24835",
    storageBucket: "expense-app-tracker-24835.firebasestorage.app",
    iosBundleId: "com.example.expenseApp",
  );

  static const FirebaseOptions macos = FirebaseOptions(
    apiKey: "AIzaSyCidOnOOaDdGCmGxLd0Q6E6R22Vncg_sZo",
    appId: "1:449203681360:ios:d860c9e4b13ad3b0857955",
    messagingSenderId: "449203681360",
    projectId: "expense-app-tracker-24835",
    storageBucket: "expense-app-tracker-24835.firebasestorage.app",
    iosBundleId: "com.example.expenseApp",
  );

  static const FirebaseOptions windows = FirebaseOptions(
    apiKey: "AIzaSyCidOnOOaDdGCmGxLd0Q6E6R22Vncg_sZo",
    appId: "1:449203681360:web:d860c9e4b13ad3b0857955",
    messagingSenderId: "449203681360",
    projectId: "expense-app-tracker-24835",
    authDomain: "expense-app-tracker-24835.firebaseapp.com",
    storageBucket: "expense-app-tracker-24835.firebasestorage.app",
  );
}
// ====== END FIREBASE CONFIGURATION ======