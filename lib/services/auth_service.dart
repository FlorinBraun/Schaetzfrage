import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/app_user.dart';

class AuthService {
  AuthService({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  static const String usersCollection = 'schaetz_users';

  Stream<User?> get authStateChanges => _auth.authStateChanges();
  User? get currentUser => _auth.currentUser;

  Future<UserCredential> signIn({
    required String email,
    required String password,
  }) {
    return _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<UserCredential> register({
    required String email,
    required String password,
    required String displayName,
  }) async {
    final trimmedName = displayName.trim();
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = credential.user;
    if (user != null) {
      await user.updateDisplayName(trimmedName);

      // Assign distinct chart color and make the very first user admin.
      final existing = await _firestore.collection(usersCollection).get();
      final isFirstUser = existing.docs.isEmpty;
      final colorIndex = existing.docs.length;

      final appUser = AppUser(
        uid: user.uid,
        displayName: trimmedName,
        email: email.trim(),
        isAdmin: isFirstUser,
        totalPoints: 0,
        colorIndex: colorIndex,
      );

      await _firestore
          .collection(usersCollection)
          .doc(user.uid)
          .set(appUser.toMap());
    }
    return credential;
  }

  Future<void> ensureUserProfile(User user) async {
    final docRef = _firestore.collection(usersCollection).doc(user.uid);
    final snap = await docRef.get();
    if (snap.exists) return;

    final existing = await _firestore.collection(usersCollection).get();
    final appUser = AppUser(
      uid: user.uid,
      displayName: (user.displayName?.trim().isNotEmpty == true)
          ? user.displayName!.trim()
          : (user.email ?? 'Spieler').split('@').first,
      email: user.email ?? '',
      isAdmin: existing.docs.isEmpty,
      totalPoints: 0,
      colorIndex: existing.docs.length,
    );
    await docRef.set(appUser.toMap());
  }

  Future<void> updateDisplayName({
    required String uid,
    required String displayName,
  }) async {
    final trimmed = displayName.trim();
    if (trimmed.length < 2) {
      throw ArgumentError('Name muss mindestens 2 Zeichen haben.');
    }
    await _auth.currentUser?.updateDisplayName(trimmed);
    await _firestore.collection(usersCollection).doc(uid).set(
      {'displayName': trimmed},
      SetOptions(merge: true),
    );
  }

  Future<void> updateFcmToken(String uid, String token) {
    return _firestore.collection(usersCollection).doc(uid).set(
      {'fcmToken': token},
      SetOptions(merge: true),
    );
  }

  Future<void> signOut() => _auth.signOut();
}
