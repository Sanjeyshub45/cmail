import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../domain/email_model.dart';

class EmailCache {
  EmailCache({FirebaseFirestore? firestore, FirebaseAuth? firebaseAuth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _firebaseAuth = firebaseAuth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _firebaseAuth;

  CollectionReference<Map<String, dynamic>>? get _emailsRef {
    final uid = _firebaseAuth.currentUser?.uid;
    if (uid == null) return null;
    return _firestore.collection('users/$uid/emails');
  }

  Stream<List<EmailModel>> watchByCategory(String categoryId) {
    final ref = _emailsRef;
    if (ref == null) return Stream.value(const <EmailModel>[]);

    return ref
        .where('category', isEqualTo: categoryId)
        .orderBy('timestamp', descending: true)
        .limit(50)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map(EmailModel.fromFirestore)
              .where((email) => !email.isTrashed)
              .toList(),
        );
  }

  Future<EmailModel?> readEmail(String emailId) async {
    final ref = _emailsRef;
    if (ref == null) return null;
    final document = await ref.doc(emailId).get();
    return document.exists ? EmailModel.fromFirestore(document) : null;
  }

  Future<String?> readSummary(String emailId) async {
    final ref = _emailsRef;
    if (ref == null) return null;
    final document = await ref.doc(emailId).get();
    return document.data()?['summaryCache'] as String?;
  }

  Future<void> saveSummary(String emailId, String summary) async {
    final ref = _emailsRef;
    if (ref == null) return;
    await ref.doc(emailId).set({
      'summaryCache': summary,
    }, SetOptions(merge: true));
  }

  Future<void> updateEmailState(
    String emailId, {
    bool? isRead,
    bool? isTrashed,
  }) async {
    final ref = _emailsRef;
    if (ref == null) return;

    final updates = <String, dynamic>{};
    if (isRead != null) updates['isRead'] = isRead;
    if (isTrashed != null) updates['isTrashed'] = isTrashed;

    if (updates.isNotEmpty) {
      await ref.doc(emailId).set(updates, SetOptions(merge: true));
    }
  }
}
