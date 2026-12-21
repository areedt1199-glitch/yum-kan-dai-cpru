import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class NotifType {
  static const newRequest = 'new_request';
  static const approved = 'approved';
  static const rejected = 'rejected';
  static const handover = 'handover';
  static const returned = 'returned';
  static const message = 'message';
  static const dispute = 'dispute';
  static const review = 'review';

  static const all = [
    newRequest,
    approved,
    rejected,
    handover,
    returned,
    message,
    dispute,
    review,
  ];

  static IconData icon(String type) {
    switch (type) {
      case newRequest:
        return Icons.inbox_rounded;
      case approved:
        return Icons.thumb_up_alt_rounded;
      case rejected:
        return Icons.block_rounded;
      case handover:
        return Icons.outbox_rounded;
      case returned:
        return Icons.task_alt_rounded;
      case message:
        return Icons.chat_rounded;
      case dispute:
        return Icons.report_problem_rounded;
      case review:
        return Icons.star_rounded;
      default:
        return Icons.notifications_rounded;
    }
  }

  static Color color(String type) {
    switch (type) {
      case approved:
      case returned:
        return const Color(0xFF0E9F6E);
      case rejected:
        return const Color(0xFFE5484D);
      case dispute:
        return const Color(0xFFD97706);
      case review:
        return const Color(0xFFFFB020);
      case handover:
        return const Color(0xFF8B5CF6);
      default:
        return const Color(0xFF2F80ED);
    }
  }
}

class AppNotification {
  final String id;
  final String type;
  final String title;
  final String body;
  final String requestId;
  final String fromId;
  final bool read;
  final DateTime? createdAt;

  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.requestId,
    required this.fromId,
    required this.read,
    this.createdAt,
  });

  factory AppNotification.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return AppNotification(
      id: doc.id,
      type: (d['type'] ?? '') as String,
      title: (d['title'] ?? '') as String,
      body: (d['body'] ?? '') as String,
      requestId: (d['requestId'] ?? '') as String,
      fromId: (d['fromId'] ?? '') as String,
      read: (d['read'] ?? false) as bool,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}
