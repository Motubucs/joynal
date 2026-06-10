import 'package:cloud_firestore/cloud_firestore.dart';

class ShowcaseThumbnail {
  final String id; // This matches the Journal ID
  final String userId;
  final String authorName;
  final String title;
  final String thumbnailUrl;
  final String lowResThumbnailUrl;
  final int likesCount;
  final int commentsCount;
  final DateTime date;
  final bool allowRemix;
  final String authorProfileImageUrl;

  ShowcaseThumbnail({
    required this.id,
    required this.userId,
    required this.authorName,
    required this.title,
    required this.thumbnailUrl,
    required this.lowResThumbnailUrl,
    required this.likesCount,
    required this.commentsCount,
    required this.date,
    required this.allowRemix,
    this.authorProfileImageUrl = '',
  });

  factory ShowcaseThumbnail.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>? ?? {};
    return ShowcaseThumbnail(
      id: doc.id,
      userId: data['userId'] ?? '',
      authorName: data['authorName'] ?? 'Unknown',
      title: data['title'] ?? '',
      thumbnailUrl: data['thumbnailUrl'] ?? '',
      lowResThumbnailUrl: data['lowResThumbnailUrl'] ?? '',
      likesCount: data['likesCount'] ?? 0,
      commentsCount: data['commentsCount'] ?? 0,
      date: data['date'] != null
          ? (data['date'] as Timestamp).toDate()
          : DateTime.now(),
      allowRemix: data['allowRemix'] ?? true,
      authorProfileImageUrl: data['authorProfileImageUrl'] ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'authorName': authorName,
      'title': title,
      'thumbnailUrl': thumbnailUrl,
      'lowResThumbnailUrl': lowResThumbnailUrl,
      'likesCount': likesCount,
      'commentsCount': commentsCount,
      'date': Timestamp.fromDate(date),
      'allowRemix': allowRemix,
      'authorProfileImageUrl': authorProfileImageUrl,
    };
  }
}
