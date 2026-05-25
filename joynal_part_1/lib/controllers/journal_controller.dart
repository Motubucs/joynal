import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import '../models/journal_model.dart';
import '../models/showcase_thumbnail_model.dart';
import '../models/user_model.dart';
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

  // Save (overwrite) all elements in a journal
  Future<void> saveJournal(JournalEntry entry) async {
    await _journals.doc(entry.id).update({
      'elements': entry.elements.map((e) => e.toMap()).toList(),
      'title': entry.title,
      'updatedAt': FieldValue.serverTimestamp(),
    });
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

    // 2. Create/Update showcase thumbnail
    final thumb = ShowcaseThumbnail(
      id: entry.id,
      userId: _uid,
      authorName: user.name,
      title: entry.title,
      thumbnailUrl: entry.thumbnailUrl, // Assuming thumbnail was generated/uploaded
      likesCount: 0,
      commentsCount: 0,
      date: entry.date,
      allowRemix: allowRemix,
    );
    batch.set(_firestore.collection('showcase_thumbnails').doc(entry.id), thumb.toMap());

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

  // Stub for uploadJournalThumbnail to resolve build error
  Future<String> uploadJournalThumbnail(dynamic pngBytes, String journalId) async {
    // TODO: Implement actual upload logic
    // For now, just return an empty string or a placeholder URL
    return '';
  }
}
