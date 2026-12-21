import 'package:cloud_firestore/cloud_firestore.dart';

class ChatMessage {
  final String id;
  final String senderId;
  final String type;
  final String text;
  final double? lat;
  final double? lng;
  final DateTime? createdAt;

  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.type,
    required this.text,
    this.lat,
    this.lng,
    this.createdAt,
  });

  bool get isLocation => type == 'location' && lat != null && lng != null;

  factory ChatMessage.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return ChatMessage(
      id: doc.id,
      senderId: (d['senderId'] ?? '') as String,
      type: (d['type'] ?? 'text') as String,
      text: (d['text'] ?? '') as String,
      lat: (d['lat'] as num?)?.toDouble(),
      lng: (d['lng'] as num?)?.toDouble(),
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}
