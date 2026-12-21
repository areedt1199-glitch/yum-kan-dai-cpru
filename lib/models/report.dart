import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class ReportStatus {
  static const open = 'open';
  static const resolved = 'resolved';
  static const dismissed = 'dismissed';

  static String label(String status) {
    switch (status) {
      case resolved:
        return 'จัดการแล้ว';
      case dismissed:
        return 'ไม่ผิดกฎ';
      default:
        return 'รอตรวจสอบ';
    }
  }

  static Color color(String status) {
    switch (status) {
      case resolved:
        return const Color(0xFF0E9F6E);
      case dismissed:
        return Colors.grey;
      default:
        return const Color(0xFFE5484D);
    }
  }
}

class Report {
  final String id;
  final String reporterId;
  final String targetId;
  final String targetType;
  final String targetName;
  final String reason;
  final String detail;
  final String status;
  final String adminNote;
  final DateTime? createdAt;
  final DateTime? resolvedAt;

  const Report({
    required this.id,
    required this.reporterId,
    required this.targetId,
    required this.targetType,
    required this.targetName,
    required this.reason,
    required this.detail,
    required this.status,
    this.adminNote = '',
    this.createdAt,
    this.resolvedAt,
  });

  bool get isOpen => status == ReportStatus.open;
  bool get isItem => targetType == 'item';
  bool get isRequest => targetType == 'request';

  factory Report.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return Report(
      id: doc.id,
      reporterId: (d['reporterId'] ?? '') as String,
      targetId: (d['targetId'] ?? '') as String,
      targetType: (d['targetType'] ?? 'user') as String,
      targetName: (d['targetName'] ?? '') as String,
      reason: (d['reason'] ?? '') as String,
      detail: (d['detail'] ?? '') as String,
      status: (d['status'] ?? ReportStatus.open) as String,
      adminNote: (d['adminNote'] ?? '') as String,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
      resolvedAt: (d['resolvedAt'] as Timestamp?)?.toDate(),
    );
  }
}
