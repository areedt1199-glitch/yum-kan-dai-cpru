import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/borrow_request.dart';
import 'notification_service.dart';

class AccountDeletionBlocked implements Exception {
  final String message;
  AccountDeletionBlocked(this.message);
  @override
  String toString() => message;
}

/// ลบบัญชีด้วยตัวเอง (ตาม PDPA และข้อกำหนดของ Google Play)
class AccountService {
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  static bool get usesGoogle =>
      _auth.currentUser?.providerData.any(
        (p) => p.providerId == 'google.com',
      ) ??
      false;

  /// ยืนยันตัวตนอีกครั้งก่อนลบ (Firebase บังคับให้ล็อกอินล่าสุดก่อนลบบัญชี)
  static Future<void> reauthenticate({String? password}) async {
    final user = _auth.currentUser!;
    if (usesGoogle) {
      final provider = GoogleAuthProvider();
      if (kIsWeb) {
        await user.reauthenticateWithPopup(provider);
      } else {
        await user.reauthenticateWithProvider(provider);
      }
      return;
    }
    // ล็อกอินซ้ำด้วยบัญชีเดิม ทำให้นับเป็นการล็อกอินล่าสุดก่อนลบบัญชี
    final email = user.email ?? '';
    final result = await _auth.signInWithEmailAndPassword(
      email: email,
      password: password ?? '',
    );
    if (result.user?.uid != user.uid) {
      throw FirebaseAuthException(code: 'user-mismatch');
    }
  }

  /// ตรวจว่ามีการยืม-คืนที่ยังค้างอยู่ไหม (อนุมัติแล้วหรือกำลังยืม)
  static Future<List<BorrowRequest>> _myRequests(String uid) async {
    final requests = _db.collection('requests');
    final results = await Future.wait([
      requests.where('borrowerId', isEqualTo: uid).get(),
      requests.where('ownerId', isEqualTo: uid).get(),
    ]);
    return [for (final s in results) ...s.docs.map(BorrowRequest.fromDoc)];
  }

  static Future<void> checkCanDelete() async {
    final uid = _auth.currentUser!.uid;
    final active = (await _myRequests(uid)).where(
      (r) =>
          r.status == RequestStatus.approved ||
          r.status == RequestStatus.borrowed,
    );
    if (active.isNotEmpty) {
      throw AccountDeletionBlocked(
        'ยังมีการยืม-คืนที่ค้างอยู่ ${active.length} รายการ '
        '(เช่น "${active.first.itemName}") กรุณาคืนหรือรับของคืนให้เรียบร้อยก่อนลบบัญชี',
      );
    }
  }

  /// ลบข้อมูลของผู้ใช้ แล้วลบบัญชี
  /// เก็บประวัติการยืม-คืนที่เสร็จแล้วไว้ เพราะเป็นหลักฐานของอีกฝ่ายด้วย
  static Future<void> deleteAccount({String? password}) async {
    await reauthenticate(password: password);
    await checkCanDelete();
    final user = _auth.currentUser!;
    final uid = user.uid;

    final batch = _db.batch();
    for (final r in await _myRequests(uid)) {
      if (r.status != RequestStatus.pending) continue;
      final ref = _db.collection('requests').doc(r.id);
      if (r.borrowerId == uid) {
        batch.delete(ref);
      } else {
        batch.update(ref, {
          'status': RequestStatus.rejected,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    }
    final items = await _db
        .collection('items')
        .where('ownerId', isEqualTo: uid)
        .get();
    for (final d in items.docs) {
      batch.delete(d.reference);
    }
    final userRef = _db.collection('users').doc(uid);
    final notifications = await userRef.collection('notifications').get();
    for (final d in notifications.docs) {
      batch.delete(d.reference);
    }
    batch.delete(userRef);
    await batch.commit();

    await NotificationService.cancelAll();
    await user.delete();
  }
}
