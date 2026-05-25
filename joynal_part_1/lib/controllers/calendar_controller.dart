import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/event_model.dart';
import '../services/auth_service.dart';

class CalendarController {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  
  // Gets the current user ID, or 'local_demo_user' if not authenticated.
  String get _currentUserId {
    final user = AuthService().currentUser;
    return user?.uid ?? 'local_demo_user';
  }

  // Collection reference
  CollectionReference get _eventsCollection => 
      _firestore.collection('events');

  // Stream of events for the current user
  Stream<List<Event>> getUserEvents() {
    return _eventsCollection
        .where('userId', isEqualTo: _currentUserId)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) => Event.fromFirestore(doc)).toList();
    });
  }

  Future<void> addEvent(String title, DateTime date, {DateTime? reminderTime}) async {
    final eventMap = {
      'userId': _currentUserId,
      'title': title,
      'date': Timestamp.fromDate(date),
      'reminderTime': reminderTime != null ? Timestamp.fromDate(reminderTime) : null,
    };
    await _eventsCollection.add(eventMap);
  }

  Future<void> updateEvent(String eventId, String title, DateTime date, {DateTime? reminderTime}) async {
    final eventMap = {
      'title': title,
      'date': Timestamp.fromDate(date),
      'reminderTime': reminderTime != null ? Timestamp.fromDate(reminderTime) : null,
    };
    await _eventsCollection.doc(eventId).update(eventMap);
  }

  Future<void> deleteEvent(String eventId) async {
    await _eventsCollection.doc(eventId).delete();
  }

  Future<void> markEventCompleted(String eventId) async {
    await _eventsCollection.doc(eventId).update({
      'isCompleted': true,
    });
  }
}
