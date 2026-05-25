import 'package:cloud_firestore/cloud_firestore.dart';
import 'auth_service.dart';

class AdminService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Check if current user is admin
  Future<bool> isCurrentUserAdmin() async {
    final uid = AuthService().currentUser?.uid;
    if (uid == null) return false;
    final doc = await _firestore.collection('users').doc(uid).get();
    return doc.data()?['isAdmin'] == true;
  }

  // Set a user's admin status (only callable by existing admins)
  Future<void> setAdminRole(String uid, bool isAdmin) async {
    final callerIsAdmin = await isCurrentUserAdmin();
    if (!callerIsAdmin) throw Exception('Unauthorized: caller is not an admin');
    await _firestore.collection('users').doc(uid).update({'isAdmin': isAdmin});
  }

  // Ban / unban a user account
  Future<void> setBanStatus(String uid, bool isBanned) async {
    final callerIsAdmin = await isCurrentUserAdmin();
    if (!callerIsAdmin) throw Exception('Unauthorized: caller is not an admin');
    await _firestore.collection('users').doc(uid).update({'isBanned': isBanned});
  }

  // Get all users (admin use)
  Stream<List<Map<String, dynamic>>> getAllUsers() {
    return _firestore.collection('users').snapshots().map((snap) => snap.docs
        .map((d) => {'uid': d.id, ...d.data()})
        .toList());
  }

  // Analytics: total user count
  Future<int> getTotalUserCount() async {
    final snap = await _firestore.collection('users').count().get();
    return snap.count ?? 0;
  }

  // Analytics: online users are tracked via 'lastSeen' field
  // (Requires client to call updateLastSeen on app resume)
  Future<int> getOnlineUserCount() async {
    final threshold = DateTime.now().subtract(const Duration(minutes: 5));
    final snap = await _firestore
        .collection('users')
        .where('lastSeen', isGreaterThan: Timestamp.fromDate(threshold))
        .count()
        .get();
    return snap.count ?? 0;
  }

  // Analytics: journals count
  Future<int> getTotalJournalCount() async {
    final snap = await _firestore.collection('journals').count().get();
    return snap.count ?? 0;
  }
}
