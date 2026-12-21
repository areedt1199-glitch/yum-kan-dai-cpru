import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

class AuthService {
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  static User? get currentUser => _auth.currentUser;
  static String get uid => _auth.currentUser!.uid;

  static Stream<User?> authChanges() => _auth.authStateChanges();

  static Future<void> signInWithEmail(String email, String password) async {
    await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  static Future<void> registerWithEmail({
    required String name,
    required String email,
    required String password,
  }) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    await cred.user!.updateDisplayName(name.trim());
    await _upsertUserDoc(cred.user!.uid, name.trim(), '', overrideName: true);
    try {
      await cred.user!.sendEmailVerification();
    } catch (_) {}
  }

  // ---------- ยืนยันอีเมล ----------

  /// บัญชี Google ยืนยันอีเมลมาแล้วโดยอัตโนมัติ
  static bool get isVerified => _auth.currentUser?.emailVerified ?? false;

  static Future<void> sendVerification() {
    return _auth.currentUser!.sendEmailVerification();
  }

  /// โหลดสถานะล่าสุดหลังผู้ใช้กดลิงก์ในอีเมล และรีเฟรช token ให้ security rules เห็น
  static Future<bool> refreshVerified() async {
    final user = _auth.currentUser;
    if (user == null) return false;
    await user.reload();
    final fresh = _auth.currentUser!;
    if (!fresh.emailVerified) return false;
    await fresh.getIdToken(true);
    await syncVerifiedFlag();
    return true;
  }

  /// บันทึกป้าย "ยืนยันแล้ว" ลงโปรไฟล์ ให้คนอื่นเห็น
  static Future<void> syncVerifiedFlag() async {
    final user = _auth.currentUser;
    if (user == null || !user.emailVerified) return;
    try {
      final ref = _db.collection('users').doc(user.uid);
      final snap = await ref.get();
      if (snap.exists && snap.data()?['emailVerified'] != true) {
        await ref.update({'emailVerified': true});
      }
    } catch (_) {}
  }

  static Future<void> signInWithGoogle() async {
    final provider = GoogleAuthProvider()
      ..addScope('email')
      ..setCustomParameters({'prompt': 'select_account'});
    final cred = kIsWeb
        ? await _auth.signInWithPopup(provider)
        : await _auth.signInWithProvider(provider);
    final user = cred.user;
    if (user != null) {
      await ensureUserDoc(user);
    }
  }

  static Future<void> ensureUserDoc(User user) {
    final name = (user.displayName?.trim().isNotEmpty ?? false)
        ? user.displayName!.trim()
        : (user.email?.split('@').first ?? 'ผู้ใช้ใหม่');
    return _upsertUserDoc(
      user.uid,
      name.length > 60 ? name.substring(0, 60) : name,
      user.photoURL ?? '',
    );
  }

  static Future<void> _upsertUserDoc(
    String uid,
    String name,
    String photo, {
    bool overrideName = false,
  }) {
    final ref = _db.collection('users').doc(uid);
    return _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (!snap.exists) {
        tx.set(ref, {
          'name': name,
          'photo': photo,
          'rating': 0,
          'ratingSum': 0,
          'ratingCount': 0,
          'returnStats': {'total': 0, 'onTime': 0, 'late': 0},
          'blocked': <String>[],
          'createdAt': FieldValue.serverTimestamp(),
        });
      } else if (overrideName && snap.data()?['name'] != name) {
        tx.update(ref, {'name': name});
      }
    });
  }

  static Future<void> sendPasswordReset(String email) {
    return _auth.sendPasswordResetEmail(email: email.trim());
  }

  static Future<void> signOut() => _auth.signOut();

  static String errorMessage(Object e) {
    if (e is FirebaseAuthException) {
      switch (e.code) {
        case 'invalid-email':
          return 'รูปแบบอีเมลไม่ถูกต้อง';
        case 'user-disabled':
          return 'บัญชีนี้ถูกระงับการใช้งาน';
        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
          return 'อีเมลหรือรหัสผ่านไม่ถูกต้อง';
        case 'email-already-in-use':
          return 'อีเมลนี้ถูกใช้สมัครแล้ว';
        case 'weak-password':
          return 'รหัสผ่านต้องมีอย่างน้อย 6 ตัวอักษร';
        case 'too-many-requests':
          return 'ลองหลายครั้งเกินไป กรุณารอสักครู่';
        case 'popup-blocked':
          return 'เบราว์เซอร์บล็อกหน้าต่างป๊อปอัป กรุณาอนุญาตแล้วลองใหม่';
        case 'missing-password':
          return 'กรุณากรอกรหัสผ่าน';
        case 'user-mismatch':
          return 'ยืนยันตัวตนไม่สำเร็จ กรุณาใช้บัญชีเดิม';
        case 'invalid-user-token':
        case 'user-token-expired':
        case 'requires-recent-login':
          return 'เซสชันหมดอายุ กรุณาออกจากระบบแล้วเข้าสู่ระบบใหม่';
        case 'network-request-failed':
          return 'ไม่มีการเชื่อมต่ออินเทอร์เน็ต';
        case 'popup-closed-by-user':
        case 'cancelled-popup-request':
        case 'web-context-canceled':
        case 'canceled':
          return 'ยกเลิกการเข้าสู่ระบบ';
        default:
          return 'เกิดข้อผิดพลาด (${e.code})';
      }
    }
    return 'เกิดข้อผิดพลาด กรุณาลองใหม่';
  }
}
