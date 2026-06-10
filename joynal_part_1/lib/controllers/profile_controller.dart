import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import '../models/user_model.dart';
import '../models/showcase_thumbnail_model.dart';
import '../services/auth_service.dart';

class ProfileController {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  String get _uid => AuthService().currentUser?.uid ?? '';

  Stream<UserModel> getUserProfile([String? uid]) {
    return _firestore
        .collection('users')
        .doc(uid ?? _uid)
        .snapshots()
        .map((doc) => UserModel.fromFirestore(doc));
  }

  Stream<List<ShowcaseThumbnail>> getUserPublicJournals(String uid) {
    return _firestore
        .collection('showcase_thumbnails')
        .where('userId', isEqualTo: uid)
        .snapshots()
        .map((snapshot) {
          final list = snapshot.docs
              .map((doc) => ShowcaseThumbnail.fromFirestore(doc))
              .toList();
          list.sort((a, b) => b.date.compareTo(a.date));
          return list;
        });
  }

  Future<void> followUser(String targetUid) async {
    if (_uid == targetUid) return;
    
    final batch = _firestore.batch();
    
    // Add to current user's following list (Wait, UserModel uses counters, following are in a subcollection for scale)
    // Actually, user said follower/following count. I'll use counters in UserModel and a 'follows' collection for the actual links.
    
    final followRef = _firestore.collection('follows').doc('${_uid}_$targetUid');
    batch.set(followRef, {
      'followerId': _uid,
      'followingId': targetUid,
      'timestamp': FieldValue.serverTimestamp(),
    });

    // Increment counts
    batch.update(_firestore.collection('users').doc(_uid), {
      'followingCount': FieldValue.increment(1),
    });
    batch.update(_firestore.collection('users').doc(targetUid), {
      'followersCount': FieldValue.increment(1),
    });

    await batch.commit();
  }

  Future<void> unfollowUser(String targetUid) async {
    final followRef = _firestore.collection('follows').doc('${_uid}_$targetUid');
    final doc = await followRef.get();
    if (!doc.exists) return;

    final batch = _firestore.batch();
    batch.delete(followRef);

    batch.update(_firestore.collection('users').doc(_uid), {
      'followingCount': FieldValue.increment(-1),
    });
    batch.update(_firestore.collection('users').doc(targetUid), {
      'followersCount': FieldValue.increment(-1),
    });

    await batch.commit();
  }

  Future<void> blockUser(String targetUid) async {
    await _firestore.collection('users').doc(_uid).update({
      'blockedUids': FieldValue.arrayUnion([targetUid]),
    });
  }

  Future<void> muteUser(String targetUid) async {
    await _firestore.collection('users').doc(_uid).update({
      'mutedUids': FieldValue.arrayUnion([targetUid]),
    });
  }

  Future<bool> isUsernameTaken(String username) async {
    final snapshot = await _firestore
        .collection('users')
        .where('name', isEqualTo: username)
        .limit(1)
        .get();
    
    if (snapshot.docs.isNotEmpty) {
      final doc = snapshot.docs.first;
      if (doc.id != _uid) return true;
    }
    return false;
  }

  Future<void> updateProfile({
    required String name,
    required String bio,
    required String accentColorHex,
    String? profileImageUrl,
  }) async {
    final data = {
      'name': name,
      'bio': bio,
      'accentColorHex': accentColorHex,
    };
    if (profileImageUrl != null) data['profileImageUrl'] = profileImageUrl;
    await _firestore.collection('users').doc(_uid).set(data, SetOptions(merge: true));
  }

  Future<String> uploadProfilePicture(File imageFile) async {
    try {
      if (_uid.isEmpty) {
        throw Exception('User not authenticated. Please log in first.');
      }

      final ref = FirebaseStorage.instance.ref('pfp/$_uid');
      
      // Delete old image if it exists
      try {
        await ref.delete();
      } catch (e) {
        // Old image might not exist, that's fine
      }

      // Upload new image with metadata
      final metadata = SettableMetadata(
        contentType: 'image/jpeg',
        customMetadata: {'userId': _uid},
      );
      
      await ref.putFile(imageFile, metadata);
      final url = await ref.getDownloadURL();
      
      // Verify URL is not empty
      if (url.isEmpty) {
        throw Exception('Failed to get download URL');
      }

      // Update Firestore
      await _firestore
          .collection('users')
          .doc(_uid)
          .set({'profileImageUrl': url}, SetOptions(merge: true));
      
      return url;
    } on FirebaseException catch (e) {
      throw Exception('Firebase Storage Error: ${e.message}');
    } catch (e) {
      throw Exception('Upload failed: $e');
    }
  }
}
