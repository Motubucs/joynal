import 'package:cloud_firestore/cloud_firestore.dart';

class UserUploadedImage {
  final String id;
  final String userId;
  final String imageUrl;
  final String storagePath;
  final DateTime uploadedAt;
  final double width;
  final double height;

  UserUploadedImage({
    required this.id,
    required this.userId,
    required this.imageUrl,
    required this.storagePath,
    required this.uploadedAt,
    required this.width,
    required this.height,
  });

  factory UserUploadedImage.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>? ?? {};
    return UserUploadedImage(
      id: doc.id,
      userId: data['userId'] ?? '',
      imageUrl: data['imageUrl'] ?? '',
      storagePath: data['storagePath'] ?? '',
      uploadedAt: data['uploadedAt'] != null
          ? (data['uploadedAt'] as Timestamp).toDate()
          : DateTime.now(),
      width: (data['width'] as num?)?.toDouble() ?? 280,
      height: (data['height'] as num?)?.toDouble() ?? 200,
    );
  }

  factory UserUploadedImage.fromMap(Map<String, dynamic> map) {
    return UserUploadedImage(
      id: map['id'] ?? '',
      userId: map['userId'] ?? '',
      imageUrl: map['imageUrl'] ?? '',
      storagePath: map['storagePath'] ?? '',
      uploadedAt: map['uploadedAt'] is DateTime
          ? map['uploadedAt'] as DateTime
          : DateTime.now(),
      width: (map['width'] as num?)?.toDouble() ?? 280,
      height: (map['height'] as num?)?.toDouble() ?? 200,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'imageUrl': imageUrl,
      'storagePath': storagePath,
      'uploadedAt': Timestamp.fromDate(uploadedAt),
      'width': width,
      'height': height,
    };
  }

  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'imageUrl': imageUrl,
      'storagePath': storagePath,
      'uploadedAt': Timestamp.fromDate(uploadedAt),
      'width': width,
      'height': height,
    };
  }
}
