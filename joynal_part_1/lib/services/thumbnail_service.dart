import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'auth_service.dart';

class ThumbnailService {
  static final FirebaseStorage _storage = FirebaseStorage.instance;
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Captures a RepaintBoundary and uploads it to Firebase Storage.
  /// Returns the download URL.
  static Future<String?> captureAndUpload(GlobalKey repaintBoundaryKey, String journalId) async {
    try {
      final uid = AuthService().currentUser?.uid;
      if (uid == null) return null;

      final boundary = repaintBoundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return null;

      // Adjust pixelRatio for higher/lower quality thumbnail
      final image = await boundary.toImage(pixelRatio: 1.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return null;

      final Uint8List pngBytes = byteData.buffer.asUint8List();

      final ref = _storage.ref('journal_thumbnails/$uid/$journalId.png');
      
      final metadata = SettableMetadata(
        contentType: 'image/png',
        customMetadata: {'userId': uid, 'journalId': journalId},
      );
      
      await ref.putData(pngBytes, metadata);
      final url = await ref.getDownloadURL();
      
      return url;
    } catch (e) {
      debugPrint('ThumbnailService.captureAndUpload error: $e');
      return null;
    }
  }

  /// Optional utility method if we need to manually force an update to collections.
  /// Note: Updating journals is usually done in JournalController.
  static Future<void> updateThumbnailInFirestore(String journalId, String url) async {
    try {
      final batch = _firestore.batch();
      final journalRef = _firestore.collection('journals').doc(journalId);
      final showcaseRef = _firestore.collection('showcase_thumbnails').doc(journalId);

      batch.update(journalRef, {'thumbnailUrl': url});
      
      // Update showcase if it exists
      final showcaseDoc = await showcaseRef.get();
      if (showcaseDoc.exists) {
        batch.update(showcaseRef, {'thumbnailUrl': url});
      }
      
      await batch.commit();
    } catch (e) {
      debugPrint('ThumbnailService.updateThumbnailInFirestore error: $e');
    }
  }
}
