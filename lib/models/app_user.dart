import 'package:cloud_firestore/cloud_firestore.dart';

class ReturnStats {
  final int total;
  final int onTime;
  final int late;

  const ReturnStats({this.total = 0, this.onTime = 0, this.late = 0});

  factory ReturnStats.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const ReturnStats();
    return ReturnStats(
      total: (map['total'] ?? 0) as int,
      onTime: (map['onTime'] ?? 0) as int,
      late: (map['late'] ?? 0) as int,
    );
  }

  Map<String, dynamic> toMap() => {
    'total': total,
    'onTime': onTime,
    'late': late,
  };

  double? get onTimePercent => total == 0 ? null : onTime * 100 / total;
}

class AppUser {
  final String id;
  final String name;
  final String photo;
  final double rating;
  final int ratingCount;
  final ReturnStats returnStats;
  final List<String> blocked;
  final DateTime? createdAt;
  final bool banned;
  final bool emailVerified;

  const AppUser({
    required this.id,
    required this.name,
    this.photo = '',
    this.rating = 0,
    this.ratingCount = 0,
    this.returnStats = const ReturnStats(),
    this.blocked = const [],
    this.createdAt,
    this.banned = false,
    this.emailVerified = false,
  });

  factory AppUser.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return AppUser(
      id: doc.id,
      name: (d['name'] ?? 'ผู้ใช้') as String,
      photo: (d['photo'] ?? '') as String,
      rating: _averageRating(d),
      ratingCount: (d['ratingCount'] ?? 0) as int,
      returnStats: ReturnStats.fromMap(
        d['returnStats'] as Map<String, dynamic>?,
      ),
      blocked: List<String>.from((d['blocked'] ?? const []) as List),
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
      banned: (d['banned'] ?? false) as bool,
      emailVerified: (d['emailVerified'] ?? false) as bool,
    );
  }

  /// สมาชิกใหม่: สมัครไม่ถึง 30 วัน หรือยังไม่เคยยืม-คืนสำเร็จ
  bool get isNewMember =>
      returnStats.total == 0 ||
      (createdAt != null && DateTime.now().difference(createdAt!).inDays < 30);

  factory AppUser.unknown(String id) => AppUser(id: id, name: 'ผู้ใช้');

  static double _averageRating(Map<String, dynamic> d) {
    final count = (d['ratingCount'] ?? 0) as int;
    final sum = d['ratingSum'];
    if (sum is num) return count == 0 ? 0 : sum / count;
    return ((d['rating'] ?? 0) as num).toDouble();
  }
}
