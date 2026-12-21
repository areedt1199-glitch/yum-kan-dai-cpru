import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'borrow_terms.dart';

class RequestStatus {
  static const pending = 'pending';
  static const approved = 'approved';
  static const borrowed = 'borrowed';
  static const returned = 'returned';
  static const rejected = 'rejected';

  static String label(String status) {
    switch (status) {
      case pending:
        return 'รออนุมัติ';
      case approved:
        return 'อนุมัติแล้ว รอรับของ';
      case borrowed:
        return 'กำลังยืม';
      case returned:
        return 'คืนแล้ว';
      case rejected:
        return 'ถูกปฏิเสธ';
      default:
        return status;
    }
  }

  static Color color(String status) {
    switch (status) {
      case pending:
        return const Color(0xFFF59E0B);
      case approved:
        return const Color(0xFF3E7BFA);
      case borrowed:
        return const Color(0xFF8B5CF6);
      case returned:
        return const Color(0xFF0E9F6E);
      case rejected:
        return const Color(0xFFE5484D);
      default:
        return Colors.grey;
    }
  }

  static IconData icon(String status) {
    switch (status) {
      case pending:
        return Icons.hourglass_top_rounded;
      case approved:
        return Icons.thumb_up_alt_rounded;
      case borrowed:
        return Icons.swap_horiz_rounded;
      case returned:
        return Icons.task_alt_rounded;
      case rejected:
        return Icons.block_rounded;
      default:
        return Icons.help_outline_rounded;
    }
  }
}

class DisputeStatus {
  static const open = 'open';
  static const resolved = 'resolved';
  static const dismissed = 'dismissed';

  static String label(String status) {
    switch (status) {
      case resolved:
        return 'ผู้ดูแลระบบจัดการเรื่องที่แจ้งแล้ว';
      case dismissed:
        return 'ผู้ดูแลระบบตรวจสอบแล้ว ไม่พบการทำผิดกติกา';
      default:
        return 'แจ้งปัญหาแล้ว รอผู้ดูแลระบบตรวจสอบ';
    }
  }

  static Color color(String status) {
    switch (status) {
      case resolved:
        return const Color(0xFF0E9F6E);
      case dismissed:
        return Colors.blueGrey;
      default:
        return const Color(0xFFF59E0B);
    }
  }
}

class BorrowRequest {
  final String id;
  final String itemId;
  final String itemName;
  final String borrowerId;
  final String borrowerName;
  final String ownerId;
  final String ownerName;
  final DateTime dueDate;
  final String status;
  final String message;
  final String handoverPhoto;
  final String returnPhoto;
  final DateTime? createdAt;
  final DateTime? borrowedAt;
  final DateTime? returnedAt;
  final String returnedBy;
  final bool? onTime;
  final bool reviewedByBorrower;
  final bool reviewedByOwner;
  final String disputeStatus;
  final String disputeNote;
  final String disputedBy;
  final BorrowTerms? terms;
  final DateTime? termsAcceptedAt;
  final DateTime? lastMessageAt;
  final String lastMessageBy;
  final DateTime? ownerReadAt;
  final DateTime? borrowerReadAt;

  const BorrowRequest({
    required this.id,
    required this.itemId,
    required this.itemName,
    required this.borrowerId,
    required this.borrowerName,
    required this.ownerId,
    required this.ownerName,
    required this.dueDate,
    required this.status,
    this.message = '',
    this.handoverPhoto = '',
    this.returnPhoto = '',
    this.createdAt,
    this.borrowedAt,
    this.returnedAt,
    this.returnedBy = '',
    this.onTime,
    this.reviewedByBorrower = false,
    this.reviewedByOwner = false,
    this.disputeStatus = '',
    this.disputeNote = '',
    this.disputedBy = '',
    this.terms,
    this.termsAcceptedAt,
    this.lastMessageAt,
    this.lastMessageBy = '',
    this.ownerReadAt,
    this.borrowerReadAt,
  });

  factory BorrowRequest.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    DateTime? time(String key) => (d[key] as Timestamp?)?.toDate();
    return BorrowRequest(
      id: doc.id,
      itemId: (d['itemId'] ?? '') as String,
      itemName: (d['itemName'] ?? '') as String,
      borrowerId: (d['borrowerId'] ?? '') as String,
      borrowerName: (d['borrowerName'] ?? '') as String,
      ownerId: (d['ownerId'] ?? '') as String,
      ownerName: (d['ownerName'] ?? '') as String,
      dueDate: time('dueDate') ?? DateTime.now(),
      status: (d['status'] ?? RequestStatus.pending) as String,
      message: (d['message'] ?? '') as String,
      handoverPhoto: (d['handoverPhoto'] ?? '') as String,
      returnPhoto: (d['returnPhoto'] ?? '') as String,
      createdAt: time('createdAt'),
      borrowedAt: time('borrowedAt'),
      returnedAt: time('returnedAt'),
      returnedBy: (d['returnedBy'] ?? '') as String,
      onTime: d['onTime'] as bool?,
      reviewedByBorrower: (d['reviewedByBorrower'] ?? false) as bool,
      reviewedByOwner: (d['reviewedByOwner'] ?? false) as bool,
      disputeStatus: (d['disputeStatus'] ?? '') as String,
      disputeNote: (d['disputeNote'] ?? '') as String,
      disputedBy: (d['disputedBy'] ?? '') as String,
      terms: d['terms'] == null
          ? null
          : BorrowTerms.fromMap(d['terms'] as Map<String, dynamic>),
      termsAcceptedAt: time('termsAcceptedAt'),
      lastMessageAt: time('lastMessageAt'),
      lastMessageBy: (d['lastMessageBy'] ?? '') as String,
      ownerReadAt: time('ownerReadAt'),
      borrowerReadAt: time('borrowerReadAt'),
    );
  }

  /// เส้นตายการคืน: สิ้นวันกำหนดคืน (dueDate เก็บไว้ที่ 12:00 ของวันนั้น)
  /// ตรงกับที่ security rules ใช้ตรวจว่าคืนตรงเวลาหรือไม่
  DateTime get returnDeadline => dueDate.add(const Duration(hours: 12));

  bool get isOverdue =>
      status == RequestStatus.borrowed &&
      DateTime.now().isAfter(returnDeadline);

  int get daysLeft {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final due = DateTime(dueDate.year, dueDate.month, dueDate.day);
    return due.difference(today).inDays;
  }

  bool get isActive =>
      status == RequestStatus.pending ||
      status == RequestStatus.approved ||
      status == RequestStatus.borrowed;

  /// แชทและการแจ้งปัญหาเปิดหลังเจ้าของอนุมัติ
  bool get chatOpen =>
      status == RequestStatus.approved ||
      status == RequestStatus.borrowed ||
      status == RequestStatus.returned;

  bool get hasDispute => disputeStatus.isNotEmpty;

  bool get disputeOpen => disputeStatus == DisputeStatus.open;

  bool isParticipant(String uid) => uid == ownerId || uid == borrowerId;

  bool hasUnreadFor(String uid) {
    final at = lastMessageAt;
    if (at == null || lastMessageBy.isEmpty || lastMessageBy == uid) {
      return false;
    }
    final readAt = uid == ownerId
        ? ownerReadAt
        : uid == borrowerId
        ? borrowerReadAt
        : null;
    if (!isParticipant(uid)) return false;
    return readAt == null || at.isAfter(readAt);
  }
}
