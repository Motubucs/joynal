import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/journal_model.dart';
import '../models/showcase_thumbnail_model.dart';
import '../services/auth_service.dart';

class ShowcaseController {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  String get _uid => AuthService().currentUser?.uid ?? '';

  Stream<List<ShowcaseThumbnail>> getPublicJournals() {
    return _firestore
        .collection('showcase_thumbnails')
        .orderBy('date', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => ShowcaseThumbnail.fromFirestore(doc))
            .toList());
  }

  Future<void> likeJournal(String journalId) async {
    final likeRef = _firestore.collection('likes').doc('${_uid}_$journalId');
    final doc = await likeRef.get();
    if (doc.exists) return; // Already liked

    final batch = _firestore.batch();
    batch.set(likeRef, {
      'userId': _uid,
      'journalId': journalId,
      'timestamp': FieldValue.serverTimestamp(),
    });

    batch.update(_firestore.collection('showcase_thumbnails').doc(journalId), {
      'likesCount': FieldValue.increment(1),
    });

    await batch.commit();
  }

  Future<void> unlikeJournal(String journalId) async {
    final likeRef = _firestore.collection('likes').doc('${_uid}_$journalId');
    final doc = await likeRef.get();
    if (!doc.exists) return;

    final batch = _firestore.batch();
    batch.delete(likeRef);

    batch.update(_firestore.collection('showcase_thumbnails').doc(journalId), {
      'likesCount': FieldValue.increment(-1),
    });

    await batch.commit();
  }

  Future<void> remixJournal(ShowcaseThumbnail thumb) async {
    if (!thumb.allowRemix) throw Exception('Remixing not allowed for this journal.');

    // 1. Fetch FULL journal content
    final originalDoc = await _firestore.collection('journals').doc(thumb.id).get();
    if (!originalDoc.exists) throw Exception('Original journal not found.');
    
    final original = JournalEntry.fromFirestore(originalDoc);

    // 2. Create a new copy for the current user
    final newRef = _firestore.collection('journals').doc();
    final remixed = JournalEntry(
      id: newRef.id,
      userId: _uid,
      title: '${original.title} (Remixed from ${thumb.authorName})',
      date: DateTime.now(), // Remix date is now
      elements: original.elements, // Copy all elements
      isPublic: false, // Remixed copy starts as private
      allowRemix: true,
      thumbnailUrl: original.thumbnailUrl,
    );

    await newRef.set(remixed.toMap());
  }

  Future<void> reportJournal(String journalId, String reason) async {
    await _firestore.collection('reports').add({
      'reporterId': _uid,
      'journalId': journalId,
      'reason': reason,
      'timestamp': FieldValue.serverTimestamp(),
      'status': 'pending',
    });
  }

  Future<void> addComment(String journalId, String text) async {
    if (text.trim().isEmpty) return;

    final userDoc = await _firestore.collection('users').doc(_uid).get();
    final userName = userDoc.data()?['name'] ?? 'Unknown';

    final batch = _firestore.batch();
    final commentRef = _firestore.collection('comments').doc();
    
    batch.set(commentRef, {
      'journalId': journalId,
      'userId': _uid,
      'userName': userName,
      'text': text.trim(),
      'timestamp': FieldValue.serverTimestamp(),
    });

    batch.update(_firestore.collection('showcase_thumbnails').doc(journalId), {
      'commentsCount': FieldValue.increment(1),
    });

    await batch.commit();
  }

  Stream<List<Map<String, dynamic>>> getComments(String journalId) {
    return _firestore
        .collection('comments')
        .where('journalId', isEqualTo: journalId)
        .snapshots()
        .map((snap) {
          final list = snap.docs.map((d) => d.data()).toList();
          list.sort((a, b) {
            final aTime = a['timestamp'] as Timestamp?;
            final bTime = b['timestamp'] as Timestamp?;
            if (aTime == null || bTime == null) return 0;
            return bTime.compareTo(aTime);
          });
          return list;
        });
  }
}
