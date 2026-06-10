import 'package:cloud_firestore/cloud_firestore.dart';

class UserModel {
  final String uid;
  final String email;
  final String name;
  final String bio;
  final String accentColorHex; // E.g., 'FFFF6D2E'
  final String profileImageUrl;
  final bool isAdmin;
  final bool isBanned;
  final int followersCount;
  final int followingCount;
  final List<String> blockedUids;
  final List<String> mutedUids;
  final DateTime? createdAt;

  UserModel({
    required this.uid,
    required this.email,
    required this.name,
    required this.bio,
    required this.accentColorHex,
    this.profileImageUrl = '',
    this.isAdmin = false,
    this.isBanned = false,
    this.followersCount = 0,
    this.followingCount = 0,
    this.blockedUids = const [],
    this.mutedUids = const [],
    this.createdAt,
  });

  factory UserModel.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>? ?? {};
    return UserModel(
      uid: data['uid'] ?? doc.id,
      email: data['email'] ?? '',
      name: data['name'] ?? '',
      bio: data['bio'] ?? '',
      accentColorHex: data['accentColorHex'] ?? 'FFFF6D2E',
      profileImageUrl: data['profileImageUrl'] ?? '',
      isAdmin: data['isAdmin'] ?? false,
      isBanned: data['isBanned'] ?? false,
      followersCount: data['followersCount'] ?? 0,
      followingCount: data['followingCount'] ?? 0,
      blockedUids: List<String>.from(data['blockedUids'] ?? []),
      mutedUids: List<String>.from(data['mutedUids'] ?? []),
      createdAt: data['createdAt'] != null 
          ? (data['createdAt'] as Timestamp).toDate() 
          : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'email': email,
      'name': name,
      'bio': bio,
      'accentColorHex': accentColorHex,
      'profileImageUrl': profileImageUrl,
      'isAdmin': isAdmin,
      'isBanned': isBanned,
      'followersCount': followersCount,
      'followingCount': followingCount,
      'blockedUids': blockedUids,
      'mutedUids': mutedUids,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : FieldValue.serverTimestamp(),
    };
  }
}
