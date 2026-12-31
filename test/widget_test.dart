import 'package:flutter_test/flutter_test.dart';
import 'package:schaetzfrage_app/firebase_options.dart';

void main() {
  test('Firebase options are configured for competition-tracker-7260c', () {
    expect(DefaultFirebaseOptions.isConfigured, isTrue);
    expect(DefaultFirebaseOptions.android.projectId, 'competition-tracker-7260c');
    expect(DefaultFirebaseOptions.ios.projectId, 'competition-tracker-7260c');
  });
}
