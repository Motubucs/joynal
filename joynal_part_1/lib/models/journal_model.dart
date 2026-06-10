import 'package:cloud_firestore/cloud_firestore.dart';
import 'journal_element.dart';

class JournalEntry {
  final String id;
  final String userId;
  final String title;
  final DateTime date;
  final List<JournalElement> elements;
  final bool isPublic;
  final bool allowRemix;
  final String thumbnailUrl;
  final String lowResThumbnailUrl;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  JournalEntry({
    required this.id,
    required this.userId,
    required this.title,
    required this.date,
    required this.elements,
    this.isPublic = false,
    this.allowRemix = true,
    this.thumbnailUrl = '',
    this.lowResThumbnailUrl = '',
    this.createdAt,
    this.updatedAt,
  });

  factory JournalEntry.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>? ?? {};
    final rawElements = data['elements'] as List<dynamic>? ?? [];
    return JournalEntry(
      id: doc.id,
      userId: data['userId'] ?? '',
      title: data['title'] ?? '',
      date: data['date'] != null
          ? (data['date'] as Timestamp).toDate()
          : DateTime.now(),
      elements: rawElements
          .map((e) => JournalElement.fromMap(Map<String, dynamic>.from(e)))
          .toList(),
      isPublic: data['isPublic'] ?? false,
      allowRemix: data['allowRemix'] ?? true,
      thumbnailUrl: data['thumbnailUrl'] ?? '',
      lowResThumbnailUrl: data['lowResThumbnailUrl'] ?? '',
      createdAt: data['createdAt'] != null
          ? (data['createdAt'] as Timestamp).toDate()
          : null,
      updatedAt: data['updatedAt'] != null
          ? (data['updatedAt'] as Timestamp).toDate()
          : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'title': title,
      'date': Timestamp.fromDate(date),
      'elements': elements.map((e) => e.toMap()).toList(),
      'isPublic': isPublic,
      'allowRemix': allowRemix,
      'thumbnailUrl': thumbnailUrl,
      'lowResThumbnailUrl': lowResThumbnailUrl,
      'createdAt': createdAt != null
          ? Timestamp.fromDate(createdAt!)
          : FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  JournalEntry copyWith({
    List<JournalElement>? elements,
    String? title,
    bool? isPublic,
    bool? allowRemix,
    String? thumbnailUrl,
    String? lowResThumbnailUrl,
  }) {
    return JournalEntry(
      id: id,
      userId: userId,
      title: title ?? this.title,
      date: date,
      elements: elements ?? this.elements,
      isPublic: isPublic ?? this.isPublic,
      allowRemix: allowRemix ?? this.allowRemix,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      lowResThumbnailUrl: lowResThumbnailUrl ?? this.lowResThumbnailUrl,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}
