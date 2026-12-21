import 'package:cloud_firestore/cloud_firestore.dart';

class Review {
  final String id;
  final String requestId;
  final String reviewerId;
  final String reviewerName;
  final String targetId;
  final String itemName;
  final String role;
  final int rating;
  final String comment;
  final DateTime? createdAt;

  const Review({
    required this.id,
    required this.requestId,
    required this.reviewerId,
    required this.reviewerName,
    required this.targetId,
    required this.itemName,
    required this.role,
    required this.rating,
    required this.comment,
    this.createdAt,
  });

  factory Review.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return Review(
      id: doc.id,
      requestId: (d['requestId'] ?? '') as String,
      reviewerId: (d['reviewerId'] ?? '') as String,
      reviewerName: (d['reviewerName'] ?? '') as String,
      targetId: (d['targetId'] ?? '') as String,
      itemName: (d['itemName'] ?? '') as String,
      role: (d['role'] ?? '') as String,
      rating: (d['rating'] ?? 0) as int,
      comment: (d['comment'] ?? '') as String,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}
