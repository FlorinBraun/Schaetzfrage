import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// FirebaseOptions for project `competition-tracker-7260c` (Competition Tracker).
class DefaultFirebaseOptions {
  static bool get isConfigured =>
      !android.apiKey.startsWith('REPLACE_WITH_');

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
          'DefaultFirebaseOptions are configured for Android, iOS, and Web.',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCWwYFnjqc_93ngD8IPUJYT3MSXwClblP8',
    appId: '1:844267615322:android:9de29260c77fd0a9355463',
    messagingSenderId: '844267615322',
    projectId: 'competition-tracker-7260c',
    storageBucket: 'competition-tracker-7260c.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyCkyn4eGi4KLbzJ9BgnA_pspQ2XYKvFcw0',
    appId: '1:844267615322:ios:aecb751d9e657c36355463',
    messagingSenderId: '844267615322',
    projectId: 'competition-tracker-7260c',
    storageBucket: 'competition-tracker-7260c.firebasestorage.app',
    iosBundleId: 'com.competitiontracker.schaetzfrageApp',
  );

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyCWwYFnjqc_93ngD8IPUJYT3MSXwClblP8',
    appId: '1:844267615322:android:9de29260c77fd0a9355463',
    messagingSenderId: '844267615322',
    projectId: 'competition-tracker-7260c',
    storageBucket: 'competition-tracker-7260c.firebasestorage.app',
  );
}
