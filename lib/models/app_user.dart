import 'package:cloud_firestore/cloud_firestore.dart';

class AppUser {
  const AppUser({
    required this.uid,
    required this.displayName,
    required this.email,
    required this.isAdmin,
    required this.totalPoints,
    required this.colorIndex,
    this.fcmToken,
    this.createdAt,
  });

  final String uid;
  final String displayName;
  final String email;
  final bool isAdmin;
  final int totalPoints;
  final int colorIndex;
  final String? fcmToken;
  final DateTime? createdAt;

  factory AppUser.fromMap(String uid, Map<String, dynamic> map) {
    final createdRaw = map['createdAt'];
    DateTime? createdAt;
    if (createdRaw is Timestamp) {
      createdAt = createdRaw.toDate();
    } else if (createdRaw is DateTime) {
      createdAt = createdRaw;
    }

    return AppUser(
      uid: uid,
      displayName: (map['displayName'] as String?)?.trim().isNotEmpty == true
          ? (map['displayName'] as String).trim()
          : (map['email'] as String? ?? 'Spieler').split('@').first,
      email: map['email'] as String? ?? '',
      isAdmin: map['isAdmin'] as bool? ?? false,
      totalPoints: (map['totalPoints'] as num?)?.toInt() ?? 0,
      colorIndex: (map['colorIndex'] as num?)?.toInt() ?? 0,
      fcmToken: map['fcmToken'] as String?,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'displayName': displayName,
      'email': email,
      'isAdmin': isAdmin,
      'totalPoints': totalPoints,
      'colorIndex': colorIndex,
      if (fcmToken != null) 'fcmToken': fcmToken,
      'createdAt': createdAt != null
          ? Timestamp.fromDate(createdAt!)
          : FieldValue.serverTimestamp(),
    };
  }
}
