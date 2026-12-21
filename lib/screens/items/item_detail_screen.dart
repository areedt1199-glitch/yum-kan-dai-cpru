import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../models/app_user.dart';
import '../../models/item.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../services/location_service.dart';
import '../../theme.dart';
import '../../utils/constants.dart';
import '../../widgets/base64_image.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/rating_stars.dart';
import '../../widgets/report_dialog.dart';
import '../../widgets/status_chip.dart';
import '../../widgets/user_avatar.dart';
import '../admin/admin_screen.dart';
import '../profile/user_profile_screen.dart';
import 'item_form_screen.dart';
import '../../widgets/verify_email.dart';
import '../../widgets/terms_card.dart';
import '../../utils/share_item.dart';

class ItemDetailScreen extends StatefulWidget {
  final String itemId;
  const ItemDetailScreen({super.key, required this.itemId});

  @override
  State<ItemDetailScreen> createState() => _ItemDetailScreenState();
}

class _ItemDetailScreenState extends State<ItemDetailScreen> {
  late final Stream<Item?> _itemStream;
  StreamSubscription<bool>? _adminSub;
  bool _isAdmin = false;
  double? _distance;

  @override
  void initState() {
    super.initState();
    _itemStream = FirestoreService.itemStream(widget.itemId);
    _adminSub = FirestoreService.isAdminStream(
      AuthService.uid,
    ).listen((v) => setState(() => _isAdmin = v));
  }

  @override
  void dispose() {
    _adminSub?.cancel();
    super.dispose();
  }

  Future<void> _computeDistance(Item item) async {
    if (!item.hasLocation || _distance != null) return;
    try {
      final p = await LocationService.currentPosition();
      if (mounted) {
        setState(() {
          _distance = LocationService.distance(
            p.latitude,
            p.longitude,
            item.lat!,
            item.lng!,
          );
        });
      }
    } catch (_) {}
  }

  Future<void> _delete(Item item) async {
    if (!item.isAvailable) {
      showSnack(
        context,
        'ลบไม่ได้ เพราะของกำลังถูกยืมหรือรอส่งมอบ',
        error: true,
      );
      return;
    }
    final ok = await confirmDialog(
      context,
      title: 'ลบรายการนี้?',
      message: 'คำขอยืมที่รออนุมัติจะถูกปฏิเสธอัตโนมัติ',
      confirmText: 'ลบ',
      danger: true,
    );
    if (!ok) return;
    try {
      await FirestoreService.deleteItem(item);
      if (mounted) {
        Navigator.pop(context);
        showSnack(context, 'ลบรายการแล้ว');
      }
    } catch (e) {
      if (mounted) showSnack(context, 'ลบไม่สำเร็จ: $e', error: true);
    }
  }

  Future<void> _block(Item item) async {
    final ok = await confirmDialog(
      context,
      title: 'บล็อก ${item.ownerName}?',
      message:
          'คุณจะไม่เห็นของจากผู้ใช้นี้ และผู้ใช้นี้จะส่งคำขอยืมถึงคุณไม่ได้',
      confirmText: 'บล็อก',
      danger: true,
    );
    if (!ok) return;
    await FirestoreService.blockUser(AuthService.uid, item.ownerId);
    if (mounted) {
      Navigator.pop(context);
      showSnack(context, 'บล็อกผู้ใช้แล้ว');
    }
  }

  Future<void> _requestBorrow(Item item) async {
    if (!await ensureEmailVerified(context)) return;
    final me = await FirestoreService.getUser(AuthService.uid);
    if (!mounted) return;
    if (me.blocked.contains(item.ownerId)) {
      showSnack(
        context,
        'คุณบล็อกผู้ใช้นี้อยู่ ยกเลิกบล็อกก่อนขอยืม',
        error: true,
      );
      return;
    }
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _BorrowSheet(item: item, me: me),
    );
    if (sent == true && mounted) {
      showSnack(context, 'ส่งคำขอยืมแล้ว รอเจ้าของอนุมัติ');
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Item?>(
      stream: _itemStream,
      builder: (context, snap) {
        if (snap.hasError) {
          return Scaffold(
            appBar: AppBar(),
            body: ErrorView(error: snap.error),
          );
        }
        if (snap.connectionState == ConnectionState.waiting) {
          return Scaffold(appBar: AppBar(), body: const LoadingView());
        }
        final item = snap.data;
        if (item == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const EmptyState(
              icon: Icons.inventory_2_outlined,
              title: 'ไม่พบรายการนี้',
              subtitle: 'อาจถูกลบไปแล้ว',
            ),
          );
        }
        final isMine = item.ownerId == AuthService.uid;
        if (item.hidden && !isMine && !_isAdmin) {
          return Scaffold(
            appBar: AppBar(),
            body: const EmptyState(
              icon: Icons.visibility_off_rounded,
              title: 'รายการนี้ถูกระงับโดยผู้ดูแลระบบ',
            ),
          );
        }
        _computeDistance(item);
        return Scaffold(
          body: CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 320,
                pinned: true,
                backgroundColor: AppColors.background,
                actions: [
                  IconButton(
                    tooltip: 'แชร์',
                    icon: const Icon(Icons.share_rounded),
                    onPressed: () => showShareItemSheet(context, item),
                  ),
                  if (_isAdmin)
                    PopupMenuButton<String>(
                      tooltip: 'เครื่องมือผู้ดูแล',
                      icon: const Icon(
                        Icons.admin_panel_settings_rounded,
                        color: AppColors.primary,
                      ),
                      onSelected: (v) async {
                        if (v == 'hide') {
                          await toggleHideItem(context, item);
                        } else if (v == 'delete') {
                          final deleted = await adminDeleteItem(context, item);
                          if (deleted && context.mounted) {
                            Navigator.pop(context);
                          }
                        }
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: 'hide',
                          child: ListTile(
                            leading: Icon(
                              item.hidden
                                  ? Icons.visibility_rounded
                                  : Icons.visibility_off_rounded,
                            ),
                            title: Text(
                              item.hidden
                                  ? 'เลิกซ่อน (ผู้ดูแล)'
                                  : 'ซ่อนรายการ (ผู้ดูแล)',
                            ),
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'delete',
                          child: ListTile(
                            leading: Icon(
                              Icons.delete_forever_rounded,
                              color: AppColors.danger,
                            ),
                            title: Text('ลบถาวร (ผู้ดูแล)'),
                          ),
                        ),
                      ],
                    ),
                  if (isMine) ...[
                    IconButton(
                      tooltip: 'แก้ไข',
                      icon: const Icon(Icons.edit_rounded),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ItemFormScreen(item: item),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'ลบ',
                      icon: const Icon(Icons.delete_outline_rounded),
                      onPressed: () => _delete(item),
                    ),
                  ] else
                    PopupMenuButton<String>(
                      onSelected: (v) {
                        if (v == 'report_item') {
                          showReportDialog(
                            context,
                            targetId: item.id,
                            targetType: 'item',
                            targetName: item.name,
                          );
                        } else if (v == 'report_user') {
                          showReportDialog(
                            context,
                            targetId: item.ownerId,
                            targetType: 'user',
                            targetName: item.ownerName,
                          );
                        } else if (v == 'block') {
                          _block(item);
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'report_item',
                          child: ListTile(
                            leading: Icon(Icons.flag_outlined),
                            title: Text('รายงานรายการนี้'),
                          ),
                        ),
                        PopupMenuItem(
                          value: 'report_user',
                          child: ListTile(
                            leading: Icon(Icons.person_off_outlined),
                            title: Text('รายงานเจ้าของ'),
                          ),
                        ),
                        PopupMenuItem(
                          value: 'block',
                          child: ListTile(
                            leading: Icon(
                              Icons.block_rounded,
                              color: AppColors.danger,
                            ),
                            title: Text('บล็อกเจ้าของ'),
                          ),
                        ),
                      ],
                    ),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  background: GestureDetector(
                    onTap: () => FullScreenImage.open(
                      context,
                      item.imageBase64,
                      item.name,
                    ),
                    child: Hero(
                      tag: 'item-${item.id}',
                      child: Base64Image(
                        data: item.imageBase64,
                        placeholderIcon: categoryIcon(item.category),
                      ),
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (item.hidden)
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.danger.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Row(
                            children: [
                              Icon(
                                Icons.visibility_off_rounded,
                                color: AppColors.danger,
                              ),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'รายการนี้ถูกซ่อนโดยผู้ดูแลระบบ '
                                  'ผู้ใช้อื่นจะไม่เห็น',
                                ),
                              ),
                            ],
                          ),
                        ),
                      Row(
                        children: [
                          StatusChip.item(item.status),
                          const SizedBox(width: 8),
                          StatusChip(
                            label: item.category,
                            color: AppColors.info,
                            icon: categoryIcon(item.category),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        item.name,
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.near_me_rounded,
                            size: 16,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            item.hasLocation
                                ? 'ห่างจากคุณ ${formatDistance(_distance)}'
                                : 'ไม่ระบุตำแหน่ง',
                            style: const TextStyle(
                              color: AppColors.primaryDark,
                            ),
                          ),
                          if (item.createdAt != null) ...[
                            const Text(
                              '  •  ',
                              style: TextStyle(color: AppColors.textMuted),
                            ),
                            Text(
                              'ลงเมื่อ ${timeAgo(item.createdAt!)}',
                              style: const TextStyle(
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (item.tags.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: item.tags
                              .map(
                                (t) => Chip(
                                  label: Text('#$t'),
                                  visualDensity: VisualDensity.compact,
                                ),
                              )
                              .toList(),
                        ),
                      ],
                      const SizedBox(height: 20),
                      const Text(
                        'รายละเอียด',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item.description.isEmpty
                            ? 'ไม่มีรายละเอียดเพิ่มเติม'
                            : item.description,
                        style: const TextStyle(fontSize: 15, height: 1.5),
                      ),
                      const SizedBox(height: 16),
                      TermsCard(terms: item.terms),
                      const SizedBox(height: 16),
                      _OwnerCard(ownerId: item.ownerId, isMine: isMine),
                      if (item.hasLocation) ...[
                        const SizedBox(height: 20),
                        const Text(
                          'บริเวณที่อยู่ (โดยประมาณ)',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        _MiniMap(lat: item.lat!, lng: item.lng!),
                      ],
                      const SizedBox(height: 100),
                    ],
                  ),
                ),
              ),
            ],
          ),
          bottomNavigationBar: isMine
              ? null
              : SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                    child: FilledButton.icon(
                      onPressed: item.isAvailable && !item.hidden
                          ? () => _requestBorrow(item)
                          : null,
                      icon: const Icon(Icons.handshake_rounded),
                      label: Text(
                        item.isAvailable ? 'ขอยืมของชิ้นนี้' : 'ถูกยืมอยู่',
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }
}

class _OwnerCard extends StatelessWidget {
  final String ownerId;
  final bool isMine;
  const _OwnerCard({required this.ownerId, required this.isMine});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AppUser>(
      future: FirestoreService.getUser(ownerId),
      builder: (context, snap) {
        final owner = snap.data;
        if (owner == null) {
          return const Card(
            child: SizedBox(
              height: 80,
              child: Center(child: CircularProgressIndicator()),
            ),
          );
        }
        final pct = owner.returnStats.onTimePercent;
        return Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: isMine
                ? null
                : () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => UserProfileScreen(userId: ownerId),
                    ),
                  ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  UserAvatar(photo: owner.photo, name: owner.name, radius: 26),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                isMine ? '${owner.name} (คุณ)' : owner.name,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                            if (owner.emailVerified) ...[
                              const SizedBox(width: 4),
                              const VerifiedBadge(),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            RatingStars(rating: owner.rating, size: 15),
                            const SizedBox(width: 6),
                            Text(
                              owner.ratingCount == 0
                                  ? 'ยังไม่มีรีวิว'
                                  : '${owner.rating.toStringAsFixed(1)} '
                                        '(${owner.ratingCount})',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                        if (pct != null)
                          Text(
                            'คืนตรงเวลา ${pct.toStringAsFixed(0)}%',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.primaryDark,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (!isMine) const Icon(Icons.chevron_right_rounded),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _MiniMap extends StatelessWidget {
  final double lat;
  final double lng;
  const _MiniMap({required this.lat, required this.lng});

  @override
  Widget build(BuildContext context) {
    final point = LatLng(lat, lng);
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: SizedBox(
        height: 180,
        child: FlutterMap(
          options: MapOptions(
            initialCenter: point,
            initialZoom: 14,
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.none,
            ),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.yumkandai.yum_kan_dai',
            ),
            CircleLayer(
              circles: [
                CircleMarker(
                  point: point,
                  radius: 600,
                  useRadiusInMeter: true,
                  color: AppColors.primary.withValues(alpha: 0.2),
                  borderColor: AppColors.primary,
                  borderStrokeWidth: 2,
                ),
              ],
            ),
            const SimpleAttributionWidget(
              source: Text('OpenStreetMap contributors'),
            ),
          ],
        ),
      ),
    );
  }
}

class _BorrowSheet extends StatefulWidget {
  final Item item;
  final AppUser me;
  const _BorrowSheet({required this.item, required this.me});

  @override
  State<_BorrowSheet> createState() => _BorrowSheetState();
}

class _BorrowSheetState extends State<_BorrowSheet> {
  late DateTime _due;
  final _message = TextEditingController();
  bool _sending = false;
  bool _accepted = false;

  int get _maxDays => widget.item.terms.maxDays;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final days = _maxDays < 3 ? _maxDays : 3;
    _due = DateTime(now.year, now.month, now.day).add(Duration(days: days));
  }

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _due,
      firstDate: today,
      lastDate: today.add(Duration(days: _maxDays)),
      helpText: 'เลือกวันที่จะคืน',
    );
    if (picked != null) setState(() => _due = picked);
  }

  Future<void> _send() async {
    setState(() => _sending = true);
    try {
      await FirestoreService.createRequest(
        item: widget.item,
        borrower: widget.me,
        dueDate: _due,
        message: _message.text.trim(),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _sending = false);
        showSnack(
          context,
          e.toString().replaceFirst('Exception: ', ''),
          error: true,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final days =
        _due
            .difference(
              DateTime(
                DateTime.now().year,
                DateTime.now().month,
                DateTime.now().day,
              ),
            )
            .inDays +
        1;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'ขอยืม "${widget.item.name}"',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 16),
            Card(
              color: AppColors.primary.withValues(alpha: 0.08),
              child: ListTile(
                leading: const Icon(
                  Icons.event_rounded,
                  color: AppColors.primary,
                ),
                title: const Text('กำหนดคืน'),
                subtitle: Text('${formatThaiDate(_due)}  ($days วัน)'),
                trailing: const Icon(Icons.edit_calendar_rounded),
                onTap: _pickDate,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _message,
              maxLines: 3,
              maxLength: 200,
              decoration: const InputDecoration(
                hintText:
                    'ข้อความถึงเจ้าของ เช่น จะนำไปใช้ทำอะไร '
                    'สะดวกรับของเวลาไหน',
              ),
            ),
            TermsCard(
              terms: widget.item.terms,
              footer: 'ยืมได้ไม่เกิน $_maxDays วัน ตามที่เจ้าของกำหนด',
            ),
            CheckboxListTile(
              value: _accepted,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              onChanged: (v) => setState(() => _accepted = v ?? false),
              title: const Text(
                'ฉันอ่านและยอมรับเงื่อนไขการยืมนี้',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'ระบบจะบันทึกไว้เป็นข้อตกลงระหว่างคุณกับเจ้าของ',
                style: TextStyle(fontSize: 12),
              ),
            ),
            const Text(
              'ระบบจะแจ้งเตือนคุณก่อนถึงวันคืน 1 วัน',
              style: TextStyle(color: AppColors.textMuted, fontSize: 13),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _sending || !_accepted ? null : _send,
              icon: _sending
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send_rounded),
              label: const Text('ส่งคำขอยืม'),
            ),
          ],
        ),
      ),
    );
  }
}
