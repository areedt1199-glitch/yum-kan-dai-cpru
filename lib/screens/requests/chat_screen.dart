import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../models/borrow_request.dart';
import '../../models/chat_message.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../services/location_service.dart';
import '../../theme.dart';
import '../../utils/constants.dart';
import '../../widgets/empty_state.dart';
import '../map/location_picker_screen.dart';

const _quickReplies = [
  'สะดวกนัดวันไหน เวลาไหน?',
  'ถึงจุดนัดแล้ว',
  'กำลังไป อีกสักครู่ถึง',
  'ขอบคุณมาก',
];

const _tileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
const _userAgent = 'com.yumkandai.yum_kan_dai';

class ChatScreen extends StatefulWidget {
  final String requestId;
  const ChatScreen({super.key, required this.requestId});

  static Future<void> open(BuildContext context, String requestId) {
    return Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => ChatScreen(requestId: requestId)));
  }

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  late final Stream<BorrowRequest?> _request;
  late final Stream<List<ChatMessage>> _messages;
  final _text = TextEditingController();
  bool _sending = false;
  DateTime? _markedFor;

  @override
  void initState() {
    super.initState();
    _request = FirestoreService.requestStream(widget.requestId);
    _messages = FirestoreService.messagesStream(widget.requestId);
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _markRead(BorrowRequest r) async {
    final uid = AuthService.uid;
    if (!r.hasUnreadFor(uid) || _markedFor == r.lastMessageAt) return;
    _markedFor = r.lastMessageAt;
    try {
      await FirestoreService.markChatRead(r, uid);
    } catch (_) {}
  }

  Future<void> _send(BorrowRequest r) async {
    final text = _text.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await FirestoreService.sendMessage(r, AuthService.uid, text: text);
      _text.clear();
    } catch (e) {
      if (mounted) showSnack(context, 'ส่งข้อความไม่สำเร็จ: $e', error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _sendMeetingPoint(BorrowRequest r) async {
    final known = LocationService.current.value;
    final picked = await LocationPickerScreen.open(
      context,
      title: 'เลือกจุดนัดพบ',
      confirmText: 'ส่งจุดนัดพบ',
      coarse: false,
      note:
          'จุดนี้จะส่งให้อีกฝ่ายเห็นในแชท แนะนำที่สาธารณะ '
          'เช่น ร้านสะดวกซื้อ ป้อมยาม หรือหน้าหมู่บ้าน',
      initial: known == null ? null : LatLng(known.latitude, known.longitude),
    );
    if (picked == null || !mounted) return;
    setState(() => _sending = true);
    try {
      await FirestoreService.sendMessage(
        r,
        AuthService.uid,
        text: 'จุดนัดพบ',
        lat: picked.latitude,
        lng: picked.longitude,
      );
    } catch (e) {
      if (mounted) showSnack(context, 'ส่งจุดนัดพบไม่สำเร็จ: $e', error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<BorrowRequest?>(
      stream: _request,
      builder: (context, snap) {
        if (snap.hasError) {
          return Scaffold(
            appBar: AppBar(),
            body: ErrorView(error: snap.error),
          );
        }
        final r = snap.data;
        if (r == null) {
          return Scaffold(appBar: AppBar(), body: const LoadingView());
        }
        final uid = AuthService.uid;
        final participant = r.isParticipant(uid);
        final canSend = participant && r.chatOpen;
        if (participant) {
          WidgetsBinding.instance.addPostFrameCallback((_) => _markRead(r));
        }
        final title = !participant
            ? '${r.ownerName} ↔ ${r.borrowerName}'
            : uid == r.ownerId
            ? r.borrowerName
            : r.ownerName;
        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(
                  r.itemName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          body: Column(
            children: [
              const _SafetyBanner(),
              Expanded(
                child: StreamBuilder<List<ChatMessage>>(
                  stream: _messages,
                  builder: (context, ms) {
                    if (ms.hasError) return ErrorView(error: ms.error);
                    final list = ms.data;
                    if (list == null) return const LoadingView();
                    if (list.isEmpty) {
                      return EmptyState(
                        icon: Icons.forum_outlined,
                        title: 'ยังไม่มีข้อความ',
                        subtitle: canSend
                            ? 'เริ่มคุยเพื่อนัดวันเวลาและจุดรับของ'
                            : null,
                      );
                    }
                    final items = list.reversed.toList();
                    return ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.all(12),
                      itemCount: items.length,
                      itemBuilder: (context, i) {
                        final m = items[i];
                        final older = i + 1 < items.length
                            ? items[i + 1]
                            : null;
                        final showDate =
                            m.createdAt != null &&
                            (older?.createdAt == null ||
                                !_sameDay(older!.createdAt!, m.createdAt!));
                        final mine = participant
                            ? m.senderId == uid
                            : m.senderId == r.borrowerId;
                        String? label;
                        if (!participant) {
                          label = m.senderId == r.ownerId
                              ? 'เจ้าของ: ${r.ownerName}'
                              : 'ผู้ยืม: ${r.borrowerName}';
                        }
                        return Column(
                          children: [
                            if (showDate) _DateChip(date: m.createdAt!),
                            _Bubble(message: m, mine: mine, label: label),
                          ],
                        );
                      },
                    );
                  },
                ),
              ),
              if (canSend)
                _composer(r)
              else
                _ClosedNotice(
                  text: !participant
                      ? 'มุมมองผู้ดูแลระบบ (อ่านอย่างเดียว)'
                      : r.status == RequestStatus.pending
                      ? 'แชทจะเปิดเมื่อเจ้าของอนุมัติคำขอ'
                      : 'คำขอนี้ปิดแล้ว ส่งข้อความไม่ได้',
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _composer(BorrowRequest r) {
    return Material(
      color: AppColors.surfaceSolid,
      elevation: 0,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: 36,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: _quickReplies
                      .map(
                        (q) => Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ActionChip(
                            visualDensity: VisualDensity.compact,
                            label: Text(
                              q,
                              style: const TextStyle(fontSize: 12),
                            ),
                            onPressed: () {
                              _text.text = q;
                              _text.selection = TextSelection.collapsed(
                                offset: q.length,
                              );
                            },
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  IconButton(
                    tooltip: 'ส่งจุดนัดพบ',
                    onPressed: _sending ? null : () => _sendMeetingPoint(r),
                    icon: const Icon(
                      Icons.add_location_alt_rounded,
                      color: AppColors.primary,
                    ),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _text,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 1000,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(r),
                      decoration: const InputDecoration(
                        hintText: 'พิมพ์ข้อความ',
                        counterText: '',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filled(
                    tooltip: 'ส่ง',
                    onPressed: _sending ? null : () => _send(r),
                    icon: _sending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String _hhmm(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

class _SafetyBanner extends StatelessWidget {
  const _SafetyBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: AppColors.warning.withValues(alpha: 0.12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: const Row(
        children: [
          Icon(Icons.shield_outlined, size: 18, color: AppColors.warning),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'นัดเจอในที่สาธารณะ อย่าโอนเงินมัดจำให้คนที่ไม่รู้จัก '
              'และคุยในแชทนี้เพื่อเก็บเป็นหลักฐาน',
              style: TextStyle(fontSize: 12, color: Color(0xFF92400E)),
            ),
          ),
        ],
      ),
    );
  }
}

class _DateChip extends StatelessWidget {
  final DateTime date;
  const _DateChip({required this.date});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          formatThaiDate(date),
          style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final ChatMessage message;
  final bool mine;
  final String? label;

  const _Bubble({required this.message, required this.mine, this.label});

  @override
  Widget build(BuildContext context) {
    final fg = mine ? Colors.white : AppColors.text;
    final time = message.createdAt == null
        ? 'กำลังส่ง...'
        : _hhmm(message.createdAt!);
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75 > 360
              ? 360
              : MediaQuery.of(context).size.width * 0.75,
        ),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 3),
          padding: message.isLocation
              ? const EdgeInsets.all(6)
              : const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            gradient: mine
                ? const LinearGradient(
                    colors: [AppColors.blue, AppColors.deepBlue],
                  )
                : null,
            color: mine ? null : AppColors.surfaceStrong,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(16),
              topRight: const Radius.circular(16),
              bottomLeft: Radius.circular(mine ? 16 : 4),
              bottomRight: Radius.circular(mine ? 4 : 16),
            ),
            boxShadow: mine ? null : null,
          ),
          child: Column(
            crossAxisAlignment: mine
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (label != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text(
                    label!,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: mine ? Colors.white70 : AppColors.sky,
                    ),
                  ),
                ),
              if (message.isLocation)
                _LocationPreview(
                  point: LatLng(message.lat!, message.lng!),
                  color: fg,
                )
              else
                Text(message.text, style: TextStyle(color: fg, fontSize: 15)),
              const SizedBox(height: 2),
              Text(
                time,
                style: TextStyle(
                  fontSize: 10,
                  color: mine ? Colors.white70 : AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LocationPreview extends StatelessWidget {
  final LatLng point;
  final Color color;

  const _LocationPreview({required this.point, required this.color});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => _MeetingPointScreen(point: point)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 230,
              height: 130,
              child: AbsorbPointer(
                child: FlutterMap(
                  options: MapOptions(initialCenter: point, initialZoom: 15),
                  children: [
                    TileLayer(
                      urlTemplate: _tileUrl,
                      userAgentPackageName: _userAgent,
                    ),
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: point,
                          width: 36,
                          height: 36,
                          alignment: Alignment.topCenter,
                          child: const Icon(
                            Icons.location_on_rounded,
                            color: AppColors.danger,
                            size: 36,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.place_rounded, size: 16, color: color),
                const SizedBox(width: 4),
                Text(
                  'จุดนัดพบ • แตะเพื่อดูแผนที่',
                  style: TextStyle(color: color, fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MeetingPointScreen extends StatelessWidget {
  final LatLng point;
  const _MeetingPointScreen({required this.point});

  @override
  Widget build(BuildContext context) {
    final me = LocationService.current.value;
    final distance = me == null
        ? null
        : LocationService.distance(
            me.latitude,
            me.longitude,
            point.latitude,
            point.longitude,
          );
    return Scaffold(
      appBar: AppBar(title: const Text('จุดนัดพบ')),
      body: Stack(
        children: [
          FlutterMap(
            options: MapOptions(initialCenter: point, initialZoom: 16),
            children: [
              TileLayer(
                urlTemplate: _tileUrl,
                userAgentPackageName: _userAgent,
              ),
              MarkerLayer(
                markers: [
                  Marker(
                    point: point,
                    width: 48,
                    height: 48,
                    alignment: Alignment.topCenter,
                    child: const Icon(
                      Icons.location_on_rounded,
                      color: AppColors.danger,
                      size: 48,
                    ),
                  ),
                ],
              ),
              const SimpleAttributionWidget(
                source: Text('OpenStreetMap contributors'),
              ),
            ],
          ),
          Positioned(
            left: 12,
            right: 12,
            bottom: 24,
            child: SafeArea(
              child: Card(
                child: ListTile(
                  leading: const Icon(
                    Icons.place_rounded,
                    color: AppColors.danger,
                  ),
                  title: Text(
                    '${point.latitude.toStringAsFixed(5)}, '
                    '${point.longitude.toStringAsFixed(5)}',
                  ),
                  subtitle: Text(
                    distance == null
                        ? 'นัดเจอในที่สาธารณะเพื่อความปลอดภัย'
                        : 'ห่างจากคุณ ${formatDistance(distance)}',
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ClosedNotice extends StatelessWidget {
  final String text;
  const _ClosedNotice({required this.text});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        color: AppColors.surfaceSolid,
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textMuted),
        ),
      ),
    );
  }
}
