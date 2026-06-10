import 'dart:io';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image/image.dart' as img;
import '../models/journal_model.dart';
import '../models/showcase_thumbnail_model.dart';
import '../models/user_model.dart';
import '../models/user_uploaded_image.dart';
import '../services/auth_service.dart';

class JournalController {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  String get _uid => AuthService().currentUser?.uid ?? '';

  CollectionReference get _journals => _firestore.collection('journals');

  // Get all journals for current user
  Stream<List<JournalEntry>> getUserJournals() {
    return _journals
        .where('userId', isEqualTo: _uid)
        .snapshots()
        .map((snap) => snap.docs.map((d) => JournalEntry.fromFirestore(d)).toList());
  }

  // Get all journals for a specific date — client-side filter avoids composite index requirement
  Future<List<JournalEntry>> getJournalsForDate(DateTime date) async {
    final snap = await _journals
        .where('userId', isEqualTo: _uid)
        .get();
    final all = snap.docs.map((d) => JournalEntry.fromFirestore(d)).toList();
    return all.where((j) =>
      j.date.year == date.year &&
      j.date.month == date.month &&
      j.date.day == date.day
    ).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  // Get first journal for a specific date (for backwards compat)
  Future<JournalEntry?> getJournalForDate(DateTime date) async {
    final list = await getJournalsForDate(date);
    return list.isEmpty ? null : list.first;
  }

  // Create a new blank journal for a date with optional title
  Future<JournalEntry> createJournal(DateTime date, {String title = ''}) async {
    final ref = _journals.doc();
    final dateStr = '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    final defaultTitle = title.isEmpty ? 'Journal - $dateStr' : title;
    
    final entry = JournalEntry(
      id: ref.id,
      userId: _uid,
      title: defaultTitle,
      date: date,
      elements: [],
    );
    await ref.set(entry.toMap());
    return entry;
  }

  Future<void> saveJournal(JournalEntry entry) async {
    final batch = _firestore.batch();
    batch.update(_journals.doc(entry.id), {
      'elements': entry.elements.map((e) => e.toMap()).toList(),
      'title': entry.title,
      'thumbnailUrl': entry.thumbnailUrl,
      'lowResThumbnailUrl': entry.lowResThumbnailUrl,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    
    try {
      final showcaseRef = _firestore.collection('showcase_thumbnails').doc(entry.id);
      final showcaseDoc = await showcaseRef.get();
      if (showcaseDoc.exists) {
        batch.update(showcaseRef, {
          'thumbnailUrl': entry.thumbnailUrl,
          'lowResThumbnailUrl': entry.lowResThumbnailUrl,
          'title': entry.title,
        });
      }
    } catch (e) {
      print('Error checking/updating showcase thumbnail: $e');
    }
    
    await batch.commit();
  }

  // Rename a journal
  Future<void> renameJournal(String journalId, String newTitle) async {
    await _journals.doc(journalId).update({
      'title': newTitle,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // Delete a journal entry
  Future<void> deleteJournal(String journalId) async {
    final batch = _firestore.batch();
    batch.delete(_journals.doc(journalId));
    batch.delete(_firestore.collection('showcase_thumbnails').doc(journalId));
    await batch.commit();
  }

  Future<void> publishJournal(JournalEntry entry, {bool allowRemix = true}) async {
    // Get user info for author name
    final userDoc = await _firestore.collection('users').doc(_uid).get();
    final user = UserModel.fromFirestore(userDoc);

    final batch = _firestore.batch();

    // 1. Update original journal
    batch.update(_journals.doc(entry.id), {
      'isPublic': true,
      'allowRemix': allowRemix,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    final thumb = ShowcaseThumbnail(
      id: entry.id,
      userId: _uid,
      authorName: user.name,
      authorProfileImageUrl: user.profileImageUrl,
      title: entry.title,
      thumbnailUrl: entry.thumbnailUrl, // Assuming thumbnail was generated/uploaded
      lowResThumbnailUrl: entry.lowResThumbnailUrl,
      likesCount: 0,
      commentsCount: 0,
      date: entry.date,
      allowRemix: allowRemix,
    );
    batch.set(_firestore.collection('showcase_thumbnails').doc(entry.id), thumb.toMap());

    await batch.commit();
  }

  Future<void> updateJournalRemixStatus(String journalId, bool allowRemix) async {
    final batch = _firestore.batch();
    batch.update(_journals.doc(journalId), {
      'allowRemix': allowRemix,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    
    final showcaseRef = _firestore.collection('showcase_thumbnails').doc(journalId);
    final showcaseDoc = await showcaseRef.get();
    if (showcaseDoc.exists) {
      batch.update(showcaseRef, {
        'allowRemix': allowRemix,
      });
    }
    await batch.commit();
  }

  Future<void> unpublishJournal(String journalId) async {
    final batch = _firestore.batch();
    batch.update(_journals.doc(journalId), {'isPublic': false});
    batch.delete(_firestore.collection('showcase_thumbnails').doc(journalId));
    await batch.commit();
  }

  // Upload an image for use on the canvas; returns download URL
  Future<String> uploadJournalImage(File imageFile, String journalId) async {
    final elementId = DateTime.now().millisecondsSinceEpoch.toString();
    final ref = _storage.ref('journal_images/$_uid/$journalId/$elementId.jpg');
    await ref.putFile(imageFile);
    return await ref.getDownloadURL();
  }

  // Upload a drawing layer image (PNG from canvas); returns download URL
  Future<String> uploadDrawingImage(File imageFile, String journalId) async {
    final elementId = DateTime.now().millisecondsSinceEpoch.toString();
    final ref = _storage.ref('journal_drawings/$_uid/$journalId/$elementId.png');
    await ref.putFile(imageFile);
    return await ref.getDownloadURL();
  }

  String generateElementId() =>
      DateTime.now().millisecondsSinceEpoch.toString();

  Future<String> uploadJournalThumbnail(Uint8List imageBytes, String journalId, {bool isLowRes = false}) async {
    final suffix = isLowRes ? '_low' : '';
    final path = 'journal_thumbnails/$_uid/$journalId$suffix.jpg';
    print('THUMBNAIL UPLOAD: Starting upload to path: $path (uid: $_uid)');
    try {
      final jpegBytes = _encodeJpeg(imageBytes, quality: isLowRes ? 75 : 90);
      final ref = _storage.ref(path);
      final metadata = SettableMetadata(contentType: 'image/jpeg');
      await ref.putData(jpegBytes, metadata);
      final downloadUrl = await ref.getDownloadURL();
      print('THUMBNAIL UPLOAD: Success! URL: $downloadUrl');
      return downloadUrl;
    } catch (e) {
      print('THUMBNAIL UPLOAD ERROR: Failed uploading to $path. Error: $e');
      return '';
    }
  }

  Uint8List _encodeJpeg(Uint8List imageBytes, {int quality = 90}) {
    final decodedImage = img.decodeImage(imageBytes);
    if (decodedImage == null) {
      throw Exception('Failed to decode image bytes for JPEG encoding.');
    }
    final encoded = img.encodeJpg(decodedImage, quality: quality);
    return Uint8List.fromList(encoded);
  }

  // ─────────────────────────────────────────────
  // User Uploaded Images (for reusable image library)
  // ─────────────────────────────────────────────

  CollectionReference get _userUploadedImages =>
      _firestore.collection('user_uploaded_images');

  List<UserUploadedImage> _sortUploadedImages(List<UserUploadedImage> images) {
    images.sort((a, b) => b.uploadedAt.compareTo(a.uploadedAt));
    return images;
  }

  // Get all uploaded images for the current user, ordered by most recent first
  Future<List<UserUploadedImage>> getUserUploadedImages() async {
    final snap = await _userUploadedImages
        .where('userId', isEqualTo: _uid)
        .get();
    return _sortUploadedImages(
      snap.docs.map((d) => UserUploadedImage.fromFirestore(d)).toList(),
    );
  }

  // Stream of user's uploaded images for real-time updates
  Stream<List<UserUploadedImage>> streamUserUploadedImages() {
    return _userUploadedImages
        .where('userId', isEqualTo: _uid)
        .snapshots()
        .map((snap) => _sortUploadedImages(
              snap.docs.map((d) => UserUploadedImage.fromFirestore(d)).toList(),
            ));
  }

  // Save image metadata after successful upload
  Future<UserUploadedImage> saveUploadedImageMetadata({
    required String imageUrl,
    required String storagePath,
    required double width,
    required double height,
  }) async {
    final doc = _userUploadedImages.doc();
    final image = UserUploadedImage(
      id: doc.id,
      userId: _uid,
      imageUrl: imageUrl,
      storagePath: storagePath,
      uploadedAt: DateTime.now(),
      width: width,
      height: height,
    );
    await doc.set(image.toFirestore());
    return image;
  }

  ({double width, double height}) _readImageDimensions(File imageFile) {
    try {
      final bytes = imageFile.readAsBytesSync();
      final decoded = img.decodeImage(bytes);
      if (decoded != null && decoded.width > 0 && decoded.height > 0) {
        return (width: decoded.width.toDouble(), height: decoded.height.toDouble());
      }
    } catch (e) {
      print('Could not read image dimensions: $e');
    }
    return (width: 280, height: 200);
  }

  // Upload image to user library with progress callback
  Future<UserUploadedImage> uploadImageToUserLibrary(
    File imageFile, {
    required Function(double) onProgress,
  }) async {
    final dimensions = _readImageDimensions(imageFile);
    final elementId = DateTime.now().millisecondsSinceEpoch.toString();
    final storagePath = 'user_library_images/$_uid/$elementId.jpg';
    final ref = _storage.ref(storagePath);

    try {
      final uploadTask = ref.putFile(imageFile);
      uploadTask.snapshotEvents.listen(
        (snapshot) {
          final total = snapshot.totalBytes;
          if (total <= 0) return;
          onProgress(snapshot.bytesTransferred / total);
        },
        onError: (_) {},
      );

      await uploadTask;
      final downloadUrl = await ref.getDownloadURL();

      return await saveUploadedImageMetadata(
        imageUrl: downloadUrl,
        storagePath: storagePath,
        width: dimensions.width,
        height: dimensions.height,
      );
    } catch (e) {
      print('Error uploading image to user library: $e');
      rethrow;
    }
  }

  // Delete uploaded image metadata
  Future<void> deleteUploadedImage(String imageId, String storagePath) async {
    try {
      // Delete from Firestore
      await _userUploadedImages.doc(imageId).delete();

      // Delete from Storage
      await _storage.ref(storagePath).delete();
    } catch (e) {
      print('Error deleting uploaded image: $e');
      rethrow;
    }
  }
}
