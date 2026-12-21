import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/app_notification.dart';
import '../models/app_user.dart';
import '../models/borrow_request.dart';
import '../models/chat_message.dart';
import '../models/item.dart';
import '../models/report.dart';
import '../models/request_photo.dart';
import '../models/review.dart';
import '../utils/constants.dart';

/// เจ้าของรหัสยืนยัน: ผู้ยืมถือรหัสรับของ เจ้าของถือรหัสรับคืน
class SecretRole {
  static const borrower = 'borrower';
  static const owner = 'owner';
}

class FirestoreService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  static CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');
  static CollectionReference<Map<String, dynamic>> get _items =>
      _db.collection('items');
  static CollectionReference<Map<String, dynamic>> get _requests =>
      _db.collection('requests');
  static CollectionReference<Map<String, dynamic>> get _reviews =>
      _db.collection('reviews');
  static CollectionReference<Map<String, dynamic>> get _reports =>
      _db.collection('reports');

  // ---------- Users ----------

  static Stream<AppUser> userStream(String uid) {
    return _users
        .doc(uid)
        .snapshots()
        .map((d) => d.exists ? AppUser.fromDoc(d) : AppUser.unknown(uid));
  }

  static Future<AppUser> getUser(String uid) async {
    final d = await _users.doc(uid).get();
    return d.exists ? AppUser.fromDoc(d) : AppUser.unknown(uid);
  }

  static Future<void> updateProfile(String uid, {String? name, String? photo}) {
    final data = <String, dynamic>{};
    if (name != null) data['name'] = name;
    if (photo != null) data['photo'] = photo;
    return _users.doc(uid).update(data);
  }

  static Future<void> blockUser(String myUid, String targetId) {
    return _users.doc(myUid).update({
      'blocked': FieldValue.arrayUnion([targetId]),
    });
  }

  static Future<void> unblockUser(String myUid, String targetId) {
    return _users.doc(myUid).update({
      'blocked': FieldValue.arrayRemove([targetId]),
    });
  }

  // ---------- Items ----------

  static Stream<List<Item>> itemsStream() {
    return _items
        .orderBy('createdAt', descending: true)
        .limit(500)
        .snapshots()
        .map((s) => s.docs.map(Item.fromDoc).toList());
  }

  static Stream<List<Item>> itemsByOwner(String ownerId) {
    return _items.where('ownerId', isEqualTo: ownerId).snapshots().map((s) {
      final list = s.docs.map(Item.fromDoc).toList();
      list.sort(
        (a, b) => (b.createdAt ?? DateTime(2100)).compareTo(
          a.createdAt ?? DateTime(2100),
        ),
      );
      return list;
    });
  }

  static Stream<Item?> itemStream(String id) {
    return _items
        .doc(id)
        .snapshots()
        .map((d) => d.exists ? Item.fromDoc(d) : null);
  }

  static Future<void> addItem(Map<String, dynamic> data) {
    return _items.add({
      ...data,
      'status': 'available',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  static Future<void> updateItem(String id, Map<String, dynamic> data) {
    return _items.doc(id).update({
      ...data,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  static Future<void> deleteItem(Item item) async {
    final reqs = await _requests
        .where('itemId', isEqualTo: item.id)
        .where('ownerId', isEqualTo: item.ownerId)
        .where('status', isEqualTo: RequestStatus.pending)
        .get();
    final batch = _db.batch();
    for (final r in reqs.docs) {
      batch.update(r.reference, {
        'status': RequestStatus.rejected,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    batch.delete(_items.doc(item.id));
    await batch.commit();
  }

  // ---------- Requests ----------

  static final Random _random = Random.secure();

  /// รหัสยืนยัน 6 หลัก สุ่มด้วยตัวสุ่มที่ปลอดภัย
  static String _newCode() =>
      List.generate(6, (_) => _random.nextInt(10)).join();

  static DocumentReference<Map<String, dynamic>> _secretRef(
    String requestId,
    String role,
  ) => _requests.doc(requestId).collection('secrets').doc(role);

  static CollectionReference<Map<String, dynamic>> _photos(String requestId) =>
      _requests.doc(requestId).collection('photos');

  static CollectionReference<Map<String, dynamic>> _messages(
    String requestId,
  ) => _requests.doc(requestId).collection('messages');

  static Map<String, dynamic> _secretData() => {
    'code': _newCode(),
    'createdAt': FieldValue.serverTimestamp(),
  };

  static Future<void> createRequest({
    required Item item,
    required AppUser borrower,
    required DateTime dueDate,
    required String message,
  }) async {
    final owner = await getUser(item.ownerId);
    if (owner.blocked.contains(borrower.id)) {
      throw Exception('ไม่สามารถส่งคำขอยืมถึงผู้ใช้นี้ได้');
    }
    final existing = await _requests
        .where('itemId', isEqualTo: item.id)
        .where('borrowerId', isEqualTo: borrower.id)
        .get();
    final hasActive = existing.docs
        .map(BorrowRequest.fromDoc)
        .any((r) => r.isActive);
    if (hasActive) {
      throw Exception('คุณมีคำขอยืมของชิ้นนี้ที่ยังดำเนินการอยู่แล้ว');
    }
    final ref = _requests.doc();
    final batch = _db.batch();
    batch.set(ref, {
      'itemId': item.id,
      'itemName': item.name,
      'borrowerId': borrower.id,
      'borrowerName': borrower.name,
      'ownerId': item.ownerId,
      'ownerName': owner.name,
      'dueDate': Timestamp.fromDate(
        DateTime(dueDate.year, dueDate.month, dueDate.day, 12),
      ),
      'message': message,
      // สำเนาเงื่อนไข ณ ตอนที่ผู้ยืมกดยอมรับ
      'terms': item.terms.toMap(),
      'termsAccepted': true,
      'termsAcceptedAt': FieldValue.serverTimestamp(),
      'status': RequestStatus.pending,
      'reviewedByBorrower': false,
      'reviewedByOwner': false,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    // รหัสรับของ: ผู้ยืมเห็นคนเดียว แล้วบอกเจ้าของตอนได้รับของ
    batch.set(_secretRef(ref.id, SecretRole.borrower), _secretData());
    await batch.commit();
    await _notify(
      to: item.ownerId,
      from: borrower.id,
      requestId: ref.id,
      type: NotifType.newRequest,
      title: 'มีคำขอยืมใหม่',
      body: '${borrower.name} ขอยืม "${item.name}"',
    );
  }

  static List<BorrowRequest> _sorted(QuerySnapshot<Map<String, dynamic>> s) {
    final list = s.docs.map(BorrowRequest.fromDoc).toList();
    list.sort(
      (a, b) => (b.createdAt ?? DateTime(2100)).compareTo(
        a.createdAt ?? DateTime(2100),
      ),
    );
    return list;
  }

  static Stream<List<BorrowRequest>> incomingRequests(String ownerId) {
    return _requests
        .where('ownerId', isEqualTo: ownerId)
        .snapshots()
        .map(_sorted);
  }

  static Stream<List<BorrowRequest>> myBorrowRequests(String borrowerId) {
    return _requests
        .where('borrowerId', isEqualTo: borrowerId)
        .snapshots()
        .map(_sorted);
  }

  static Stream<BorrowRequest?> requestStream(String id) {
    return _requests
        .doc(id)
        .snapshots()
        .map((d) => d.exists ? BorrowRequest.fromDoc(d) : null);
  }

  static Future<void> approveRequest(BorrowRequest r) async {
    final others = await _requests
        .where('itemId', isEqualTo: r.itemId)
        .where('ownerId', isEqualTo: r.ownerId)
        .where('status', isEqualTo: RequestStatus.pending)
        .get();
    final ownerSecret = _secretRef(r.id, SecretRole.owner);
    final hasSecret = (await ownerSecret.get()).exists;
    final batch = _db.batch();
    for (final o in others.docs) {
      if (o.id == r.id) continue;
      batch.update(o.reference, {
        'status': RequestStatus.rejected,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    batch.update(_requests.doc(r.id), {
      'status': RequestStatus.approved,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    batch.update(_items.doc(r.itemId), {
      'status': 'borrowed',
      'updatedAt': FieldValue.serverTimestamp(),
    });
    // รหัสรับคืน: เจ้าของเห็นคนเดียว แล้วบอกผู้ยืมตอนได้ของคืน
    if (!hasSecret) batch.set(ownerSecret, _secretData());
    await batch.commit();
    await _notify(
      to: r.borrowerId,
      from: r.ownerId,
      requestId: r.id,
      type: NotifType.approved,
      title: 'คำขอยืมได้รับการอนุมัติ',
      body: '"${r.itemName}" คุยนัดรับของกับ ${r.ownerName} ในแชทได้เลย',
    );
    for (final o in others.docs) {
      if (o.id == r.id) continue;
      final other = BorrowRequest.fromDoc(o);
      await _notify(
        to: other.borrowerId,
        from: r.ownerId,
        requestId: other.id,
        type: NotifType.rejected,
        title: 'คำขอยืมถูกปฏิเสธ',
        body: '"${r.itemName}" ถูกให้ผู้อื่นยืมแล้ว',
      );
    }
  }

  static Future<void> rejectRequest(BorrowRequest r) async {
    final batch = _db.batch();
    batch.update(_requests.doc(r.id), {
      'status': RequestStatus.rejected,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    if (r.status == RequestStatus.approved) {
      batch.update(_items.doc(r.itemId), {
        'status': 'available',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
    await _notify(
      to: r.borrowerId,
      from: r.ownerId,
      requestId: r.id,
      type: NotifType.rejected,
      title: 'คำขอยืมถูกปฏิเสธ',
      body: '${r.ownerName} ปฏิเสธคำขอยืม "${r.itemName}"',
    );
  }

  static Future<void> cancelRequest(BorrowRequest r) {
    return _requests.doc(r.id).delete();
  }

  // ---------- รหัสยืนยันสองฝ่าย ----------

  /// สร้างรหัสให้คำขอเก่าที่ยังไม่มีรหัส (สร้างได้เฉพาะเจ้าของรหัส)
  static Future<void> ensureSecret(String requestId, String role) async {
    try {
      final ref = _secretRef(requestId, role);
      if ((await ref.get()).exists) return;
      await ref.set(_secretData());
    } catch (_) {}
  }

  static Stream<String?> secretStream(String requestId, String role) {
    return _secretRef(
      requestId,
      role,
    ).snapshots().map((d) => d.data()?['code'] as String?);
  }

  // ---------- รูปหลักฐาน (บันทึกแล้วแก้ไข/ลบไม่ได้) ----------

  static Map<String, dynamic> _photoData(String uid, String image) => {
    'image': image,
    'uid': uid,
    'createdAt': FieldValue.serverTimestamp(),
  };

  static Stream<Map<String, RequestPhoto>> photosStream(String requestId) {
    return _photos(requestId).snapshots().map(
      (s) => {for (final d in s.docs) d.id: RequestPhoto.fromDoc(d)},
    );
  }

  static Future<void> addPhoto(
    String requestId,
    String slot,
    String uid,
    String image,
  ) {
    return _photos(requestId).doc(slot).set(_photoData(uid, image));
  }

  /// เจ้าของส่งมอบของ: ต้องกรอกรหัสรับของของผู้ยืมและถ่ายรูป
  static Future<void> confirmHandover(
    BorrowRequest r,
    String ownerId,
    String code,
    String image,
  ) async {
    final batch = _db.batch();
    batch.update(_requests.doc(r.id), {
      'status': RequestStatus.borrowed,
      'handoverCode': code,
      'borrowedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    batch.set(
      _photos(r.id).doc(PhotoSlot.handoverOwner),
      _photoData(ownerId, image),
    );
    await batch.commit();
    await _notify(
      to: r.borrowerId,
      from: ownerId,
      requestId: r.id,
      type: NotifType.handover,
      title: 'รับของเรียบร้อย เริ่มนับเวลายืม',
      body: '"${r.itemName}" กำหนดคืน ${formatThaiDate(r.dueDate)}',
    );
  }

  /// ปิดการยืม: ผู้ยืมกรอกรหัสรับคืนของเจ้าของ หรือเจ้าของยืนยันรับคืนเอง (code = null)
  static Future<void> completeReturn(
    BorrowRequest r,
    String uid,
    String image, {
    String? code,
  }) async {
    final byBorrower = uid == r.borrowerId;
    final onTime = DateTime.now().isBefore(r.returnDeadline);
    final userRef = _users.doc(r.borrowerId);
    final itemRef = _items.doc(r.itemId);
    await _db.runTransaction((tx) async {
      final userSnap = await tx.get(userRef);
      final itemSnap = await tx.get(itemRef);
      final stats = ReturnStats.fromMap(
        userSnap.data()?['returnStats'] as Map<String, dynamic>?,
      );
      tx.set(
        _photos(
          r.id,
        ).doc(byBorrower ? PhotoSlot.returnBorrower : PhotoSlot.returnOwner),
        _photoData(uid, image),
      );
      tx.update(_requests.doc(r.id), {
        'status': RequestStatus.returned,
        'returnedAt': FieldValue.serverTimestamp(),
        'returnedBy': uid,
        'onTime': onTime,
        'updatedAt': FieldValue.serverTimestamp(),
        'returnCode': ?code,
      });
      if (itemSnap.exists) {
        tx.update(itemRef, {
          'status': 'available',
          'updatedAt': FieldValue.serverTimestamp(),
          'lastRequestId': r.id,
        });
      }
      if (userSnap.exists) {
        tx.update(userRef, {
          'returnStats': ReturnStats(
            total: stats.total + 1,
            onTime: stats.onTime + (onTime ? 1 : 0),
            late: stats.late + (onTime ? 0 : 1),
          ).toMap(),
          'lastReturnId': r.id,
        });
      }
    });
    await _notify(
      to: byBorrower ? r.ownerId : r.borrowerId,
      from: uid,
      requestId: r.id,
      type: NotifType.returned,
      title: byBorrower ? 'ผู้ยืมคืนของแล้ว' : 'เจ้าของยืนยันรับคืนแล้ว',
      body: '"${r.itemName}" ปิดการยืมเรียบร้อย อย่าลืมให้รีวิวกัน',
    );
  }

  // ---------- แชท ----------

  static Stream<List<ChatMessage>> messagesStream(String requestId) {
    return _messages(
      requestId,
    ).orderBy('createdAt').limitToLast(300).snapshots().map((s) {
      final list = s.docs.map(ChatMessage.fromDoc).toList();
      // ข้อความที่กำลังส่ง (ยังไม่มีเวลาจากเซิร์ฟเวอร์) ให้อยู่ท้ายสุด
      list.sort((a, b) {
        final ta = a.createdAt;
        final tb = b.createdAt;
        if (ta == null && tb == null) return 0;
        if (ta == null) return 1;
        if (tb == null) return -1;
        return ta.compareTo(tb);
      });
      return list;
    });
  }

  static Future<void> sendMessage(
    BorrowRequest r,
    String senderId, {
    required String text,
    double? lat,
    double? lng,
  }) async {
    final isLocation = lat != null && lng != null;
    final batch = _db.batch();
    batch.set(_messages(r.id).doc(), {
      'senderId': senderId,
      'type': isLocation ? 'location' : 'text',
      'text': text,
      'lat': ?lat,
      'lng': ?lng,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.update(_requests.doc(r.id), {
      'lastMessageAt': FieldValue.serverTimestamp(),
      'lastMessageBy': senderId,
    });
    await batch.commit();
    final byOwner = senderId == r.ownerId;
    await _notify(
      to: byOwner ? r.borrowerId : r.ownerId,
      from: senderId,
      requestId: r.id,
      type: NotifType.message,
      title: 'ข้อความใหม่จาก ${byOwner ? r.ownerName : r.borrowerName}',
      body: isLocation
          ? 'ส่งจุดนัดพบเรื่อง "${r.itemName}"'
          : (text.length > 120 ? '${text.substring(0, 120)}...' : text),
      // แชทเดียวกันใช้แจ้งเตือนอันเดียว อัปเดตเป็นข้อความล่าสุด
      docId: 'chat_${r.id}',
    );
  }

  static Future<void> markChatRead(BorrowRequest r, String uid) {
    final field = uid == r.ownerId ? 'ownerReadAt' : 'borrowerReadAt';
    return _requests.doc(r.id).update({field: Timestamp.now()});
  }

  // ---------- แจ้งปัญหา ----------

  static Future<void> openDispute(
    BorrowRequest r, {
    required String reporterId,
    required String reason,
    required String detail,
  }) async {
    final byOwner = reporterId == r.ownerId;
    final batch = _db.batch();
    batch.set(_reports.doc(), {
      'reporterId': reporterId,
      'targetId': r.id,
      'targetType': 'request',
      'targetName': '${r.itemName} (${r.ownerName} ↔ ${r.borrowerName})',
      'againstId': byOwner ? r.borrowerId : r.ownerId,
      'reporterRole': byOwner ? 'owner' : 'borrower',
      'reason': reason,
      'detail': detail,
      'status': ReportStatus.open,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.update(_requests.doc(r.id), {
      'disputeStatus': DisputeStatus.open,
      'disputedBy': reporterId,
      'disputedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
    await _notify(
      to: byOwner ? r.borrowerId : r.ownerId,
      from: reporterId,
      requestId: r.id,
      type: NotifType.dispute,
      title: 'มีการแจ้งปัญหา',
      body:
          '${byOwner ? r.ownerName : r.borrowerName} แจ้งปัญหาเรื่อง '
          '"${r.itemName}" ถึงผู้ดูแลระบบ',
    );
  }

  // ---------- Reviews ----------

  static Future<void> submitReview({
    required BorrowRequest request,
    required String reviewerId,
    required String reviewerName,
    required int rating,
    required String comment,
  }) async {
    final isBorrower = reviewerId == request.borrowerId;
    final targetId = isBorrower ? request.ownerId : request.borrowerId;
    final reviewRef = _reviews.doc('${request.id}_$reviewerId');
    final targetRef = _users.doc(targetId);
    await _db.runTransaction((tx) async {
      final targetSnap = await tx.get(targetRef);
      final data = targetSnap.data() ?? {};
      final oldCount = (data['ratingCount'] ?? 0) as int;
      final oldSum = (data['ratingSum'] ?? 0) as int;
      tx.set(reviewRef, {
        'requestId': request.id,
        'reviewerId': reviewerId,
        'reviewerName': reviewerName,
        'targetId': targetId,
        'itemName': request.itemName,
        'role': isBorrower ? 'borrower' : 'owner',
        'rating': rating,
        'comment': comment,
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (targetSnap.exists) {
        tx.update(targetRef, {
          'ratingSum': oldSum + rating,
          'ratingCount': oldCount + 1,
          'lastReviewId': reviewRef.id,
        });
      }
      tx.update(_requests.doc(request.id), {
        isBorrower ? 'reviewedByBorrower' : 'reviewedByOwner': true,
      });
    });
    await _notify(
      to: targetId,
      from: reviewerId,
      requestId: request.id,
      type: NotifType.review,
      title: 'คุณได้รับรีวิวใหม่',
      body: '$reviewerName ให้ $rating ดาว เรื่อง "${request.itemName}"',
    );
  }

  // ---------- แจ้งเตือนในแอพ (กระดิ่ง) ----------

  static CollectionReference<Map<String, dynamic>> _notifications(String uid) =>
      _users.doc(uid).collection('notifications');

  /// เขียนแจ้งเตือนถึงอีกฝ่ายของคำขอ (ไม่ทำให้การทำรายการหลักล้ม ถ้าส่งไม่สำเร็จ)
  static Future<void> _notify({
    required String to,
    required String from,
    required String requestId,
    required String type,
    required String title,
    required String body,
    String? docId,
  }) async {
    if (to.isEmpty || to == from) return;
    try {
      final col = _notifications(to);
      await (docId == null ? col.doc() : col.doc(docId)).set({
        'type': type,
        'title': title,
        'body': body,
        'requestId': requestId,
        'fromId': from,
        'read': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  static Stream<List<AppNotification>> notificationsStream(String uid) {
    return _notifications(uid)
        .orderBy('createdAt', descending: true)
        .limit(100)
        .snapshots()
        .map((s) => s.docs.map(AppNotification.fromDoc).toList());
  }

  static Future<void> markNotificationRead(String uid, String id) {
    return _notifications(uid).doc(id).update({'read': true});
  }

  static Future<void> markAllNotificationsRead(
    String uid,
    List<AppNotification> list,
  ) async {
    final batch = _db.batch();
    for (final n in list.where((n) => !n.read)) {
      batch.update(_notifications(uid).doc(n.id), {'read': true});
    }
    await batch.commit();
  }

  static Stream<List<Review>> reviewsFor(String uid) {
    return _reviews.where('targetId', isEqualTo: uid).snapshots().map((s) {
      final list = s.docs.map(Review.fromDoc).toList();
      list.sort(
        (a, b) => (b.createdAt ?? DateTime(2100)).compareTo(
          a.createdAt ?? DateTime(2100),
        ),
      );
      return list;
    });
  }

  // ---------- Reports ----------

  static Future<void> report({
    required String reporterId,
    required String targetId,
    required String targetType,
    required String reason,
    required String detail,
    String targetName = '',
  }) {
    return _reports.add({
      'reporterId': reporterId,
      'targetId': targetId,
      'targetType': targetType,
      'targetName': targetName,
      'reason': reason,
      'detail': detail,
      'status': ReportStatus.open,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // ---------- Admin ----------

  static Stream<bool> isAdminStream(String uid) {
    return _db
        .collection('admins')
        .doc(uid)
        .snapshots()
        .map((d) => d.exists)
        .handleError((_) => false);
  }

  static Stream<List<Report>> reportsStream() {
    return _reports.snapshots().map((s) {
      final list = s.docs.map(Report.fromDoc).toList();
      list.sort(
        (a, b) => (b.createdAt ?? DateTime(2100)).compareTo(
          a.createdAt ?? DateTime(2100),
        ),
      );
      return list;
    });
  }

  static Future<void> setReportStatus(
    Report report,
    String status,
    String adminId, {
    String note = '',
  }) async {
    final batch = _db.batch();
    batch.update(_reports.doc(report.id), {
      'status': status,
      'resolvedBy': adminId,
      'resolvedAt': FieldValue.serverTimestamp(),
      'adminNote': note,
    });
    if (report.isRequest) {
      batch.update(_requests.doc(report.targetId), {
        'disputeStatus': status,
        'disputeNote': note,
      });
    }
    await batch.commit();
  }

  static Stream<List<AppUser>> allUsersStream() {
    return _users.limit(1000).snapshots().map((s) {
      final list = s.docs.map(AppUser.fromDoc).toList();
      list.sort(
        (a, b) => (b.createdAt ?? DateTime(2100)).compareTo(
          a.createdAt ?? DateTime(2100),
        ),
      );
      return list;
    });
  }

  static Future<void> setUserBanned(
    String uid,
    bool banned,
    String adminId,
  ) async {
    final items = await _items.where('ownerId', isEqualTo: uid).get();
    final batch = _db.batch();
    batch.update(_users.doc(uid), {
      'banned': banned,
      'bannedBy': adminId,
      'bannedAt': FieldValue.serverTimestamp(),
    });
    for (final i in items.docs) {
      batch.update(i.reference, {
        'hidden': banned,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  }

  static Future<void> setItemHidden(String itemId, bool hidden) {
    return _items.doc(itemId).update({
      'hidden': hidden,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  static Future<Map<String, int>> adminStats() async {
    Future<int> count(Query<Map<String, dynamic>> q) async =>
        (await q.count().get()).count ?? 0;
    final results = await Future.wait([
      count(_users),
      count(_users.where('banned', isEqualTo: true)),
      count(_items),
      count(_items.where('status', isEqualTo: 'borrowed')),
      count(_requests),
      count(_requests.where('status', isEqualTo: RequestStatus.borrowed)),
      count(_reports.where('status', isEqualTo: ReportStatus.open)),
      count(_reviews),
    ]);
    return {
      'users': results[0],
      'banned': results[1],
      'items': results[2],
      'itemsBorrowed': results[3],
      'requests': results[4],
      'borrowing': results[5],
      'openReports': results[6],
      'reviews': results[7],
    };
  }
}
