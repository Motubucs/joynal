import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// Service for communicating with JOY AI assistant via Firebase Cloud Functions.
class AIService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final FirebaseFunctions _functions = FirebaseFunctions.instanceFor(
    region: 'us-central1',
  );

  /// Checks current user's AI usage and quota.
  Future<Map<String, dynamic>> getAIUsage() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception('User not authenticated');
      
      final doc = await _firestore.collection('ai_usage').doc(user.email).get();
      
      if (!doc.exists) {
        return {
          'totalRequests': 0,
          'totalTokens': 0,
          'remainingQuota': 500000,
          'monthlyRequests': 0,
          'monthlyLimit': 100,
          'canUseAI': true,
          'message': 'Ready to help!',
        };
      }
      
      final data = doc.data() as Map<String, dynamic>;
      return {
        'totalRequests': data['totalRequests'] ?? 0,
        'totalTokens': data['totalTokens'] ?? 0,
        'remainingQuota': data['remainingQuota'] ?? 500000,
        'monthlyRequests': data['monthlyRequests'] ?? 0,
        'monthlyLimit': 100,
        'canUseAI': (data['remainingQuota'] ?? 500000) > 0 && (data['monthlyRequests'] ?? 0) < 100,
        'message': data['message'] ?? 'Ready to help!',
      };
    } catch (e) {
      debugPrint('Error checking AI usage: $e');
      return {'canUseAI': false, 'message': 'Error checking quota'};
    }
  }

  /// Uploads a temporary screenshot to Firebase Storage.
  Future<String> uploadScreenshot(Uint8List imageBytes, String journalId) async {
    try {
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = 'ai_temp/${journalId}_$timestamp.png';
      
      final ref = _storage.ref(fileName);
      await ref.putData(imageBytes);
      
      return await ref.getDownloadURL();
    } catch (e) {
      debugPrint('Error uploading screenshot: $e');
      rethrow;
    }
  }

  /// Calls Cloud Function to summarize the journal.
  Future<String> summarizeJournal({
    String? screenshotUrl,
    String? screenshotBase64,
    required String journalTitle,
    required String journalText,
    required DateTime journalDate,
  }) async {
    try {
      final payload = {
        if (screenshotUrl != null) 'screenshotUrl': screenshotUrl,
        if (screenshotBase64 != null) 'screenshotBase64': screenshotBase64,
        'journalTitle': journalTitle,
        'journalText': journalText,
        'journalDate': journalDate.toIso8601String(),
      };

      final result = await _functions.httpsCallable('summarizeJournal').call(payload);
      
      return result.data['summary'] ?? 'No summary available';
    } on FirebaseFunctionsException catch (e) {
      debugPrint('Cloud Function error: ${e.code} - ${e.message}');
      throw Exception(e.message ?? 'Cloud Function failed');
    }
  }

  /// Calls Cloud Function to get suggestions for journal improvements.
  Future<String> suggestJournalChanges({
    String? screenshotUrl,
    String? screenshotBase64,
    required String journalTitle,
    required String journalText,
    required DateTime journalDate,
  }) async {
    try {
      final payload = {
        if (screenshotUrl != null) 'screenshotUrl': screenshotUrl,
        if (screenshotBase64 != null) 'screenshotBase64': screenshotBase64,
        'journalTitle': journalTitle,
        'journalText': journalText,
        'journalDate': journalDate.toIso8601String(),
      };

      final result = await _functions.httpsCallable('suggestJournalChanges').call(payload);
      
      return result.data['suggestions'] ?? 'No suggestions available';
    } on FirebaseFunctionsException catch (e) {
      debugPrint('Cloud Function error: ${e.code} - ${e.message}');
      throw Exception(e.message ?? 'Cloud Function failed');
    }
  }

  /// Calls Cloud Function to generate journaling ideas.
  Future<String> generateJournalIdeas({
    String? screenshotUrl,
    String? screenshotBase64,
    required String journalTitle,
    required String journalText,
    required DateTime journalDate,
  }) async {
    try {
      final payload = {
        if (screenshotUrl != null) 'screenshotUrl': screenshotUrl,
        if (screenshotBase64 != null) 'screenshotBase64': screenshotBase64,
        'journalTitle': journalTitle,
        'journalText': journalText,
        'journalDate': journalDate.toIso8601String(),
      };

      final result = await _functions.httpsCallable('generateJournalIdeas').call(payload);
      
      return result.data['ideas'] ?? 'No ideas available';
    } on FirebaseFunctionsException catch (e) {
      debugPrint('Cloud Function error: ${e.code} - ${e.message}');
      throw Exception(e.message ?? 'Cloud Function failed');
    }
  }

  /// Deletes a temporary screenshot after use.
  Future<void> deleteTemporaryScreenshot(String screenshotUrl) async {
    try {
      // Delete from storage
      await _storage.refFromURL(screenshotUrl).delete();
    } catch (e) {
      debugPrint('Error deleting temporary screenshot: $e');
      // Don't rethrow - cleanup is non-critical
    }
  }
}
