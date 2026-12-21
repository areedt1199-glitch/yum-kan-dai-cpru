import 'package:cloud_firestore/cloud_firestore.dart';

import 'borrow_terms.dart';

class Item {
  final String id;
  final String name;
  final String description;
  final String category;
  final List<String> tags;
  final String imageBase64;
  final String ownerId;
  final String ownerName;
  final String status;
  final BorrowTerms terms;
  final bool hidden;
  final double? lat;
  final double? lng;
  final DateTime? createdAt;

  const Item({
    required this.id,
    required this.name,
    required this.description,
    required this.category,
    required this.tags,
    required this.imageBase64,
    required this.ownerId,
    required this.ownerName,
    required this.status,
    this.hidden = false,
    this.terms = const BorrowTerms(),
    this.lat,
    this.lng,
    this.createdAt,
  });

  bool get isAvailable => status == 'available';
  bool get hasLocation => lat != null && lng != null;

  factory Item.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return Item(
      id: doc.id,
      name: (d['name'] ?? '') as String,
      description: (d['description'] ?? '') as String,
      category: (d['category'] ?? 'อื่น ๆ') as String,
      tags: List<String>.from((d['tags'] ?? const []) as List),
      imageBase64: (d['imageBase64'] ?? '') as String,
      ownerId: (d['ownerId'] ?? '') as String,
      ownerName: (d['ownerName'] ?? '') as String,
      status: (d['status'] ?? 'available') as String,
      hidden: (d['hidden'] ?? false) as bool,
      terms: BorrowTerms.fromItemData(d),
      lat: (d['lat'] as num?)?.toDouble(),
      lng: (d['lng'] as num?)?.toDouble(),
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  bool matchesQuery(String query) {
    if (query.isEmpty) return true;
    final q = query.toLowerCase();
    return name.toLowerCase().contains(q) ||
        description.toLowerCase().contains(q) ||
        category.toLowerCase().contains(q) ||
        tags.any((t) => t.toLowerCase().contains(q));
  }
}
