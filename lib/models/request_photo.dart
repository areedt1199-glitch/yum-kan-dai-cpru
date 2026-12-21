import 'package:cloud_firestore/cloud_firestore.dart';

/// ช่องรูปหลักฐาน 4 ช่อง: ตอนส่งมอบและตอนคืน ฝ่ายละ 1 รูป
class PhotoSlot {
  static const handoverOwner = 'handover_owner';
  static const handoverBorrower = 'handover_borrower';
  static const returnBorrower = 'return_borrower';
  static const returnOwner = 'return_owner';
}

class RequestPhoto {
  final String slot;
  final String image;
  final String uid;
  final DateTime? createdAt;

  const RequestPhoto({
    required this.slot,
    required this.image,
    required this.uid,
    this.createdAt,
  });

  factory RequestPhoto.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return RequestPhoto(
      slot: doc.id,
      image: (d['image'] ?? '') as String,
      uid: (d['uid'] ?? '') as String,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}
