import 'package:cloud_firestore/cloud_firestore.dart';

class Event {
  final String id;
  final String userId;
  final String title;
  final DateTime date;
  final DateTime? reminderTime;
  final bool isCompleted;

  Event({
    required this.id,
    required this.userId,
    required this.title,
    required this.date,
    this.reminderTime,
    this.isCompleted = false,
  });

  factory Event.fromFirestore(DocumentSnapshot doc) {
    Map data = doc.data() as Map;
    return Event(
      id: doc.id,
      userId: data['userId'] ?? '',
      title: data['title'] ?? '',
      date: (data['date'] as Timestamp).toDate(),
      reminderTime: data['reminderTime'] != null
          ? (data['reminderTime'] as Timestamp).toDate()
          : null,
      isCompleted: data['isCompleted'] ?? false,
    );
  }

  Event copyWith({
    String? id,
    String? userId,
    String? title,
    DateTime? date,
    DateTime? reminderTime,
    bool? isCompleted,
  }) {
    return Event(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      date: date ?? this.date,
      reminderTime: reminderTime ?? this.reminderTime,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'title': title,
      'date': Timestamp.fromDate(date),
      'reminderTime': reminderTime != null ? Timestamp.fromDate(reminderTime!) : null,
      'isCompleted': isCompleted,
    };
  }
}
