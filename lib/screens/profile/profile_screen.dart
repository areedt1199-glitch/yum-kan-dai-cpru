import 'package:flutter/material.dart';

import '../../models/app_user.dart';
import '../../models/item.dart';
import '../../models/review.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../services/image_service.dart';
import '../../services/notification_service.dart';
import '../../theme.dart';
import '../../utils/constants.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/item_card.dart';
import '../../widgets/user_avatar.dart';
import '../admin/admin_screen.dart';
import '../items/item_detail_screen.dart';
import '../items/item_form_screen.dart';
import 'profile_widgets.dart';
import 'user_profile_screen.dart';
import '../../widgets/verify_email.dart';
import '../../services/account_service.dart';
import '../legal/privacy_policy_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final Stream<AppUser> _me;
  late final Stream<List<Item>> _myItems;
  late final Stream<List<Review>> _reviews;
  late final Stream<bool> _isAdmin;

  @override
  void initState() {
    super.initState();
    final uid = AuthService.uid;
    _me = FirestoreService.userStream(uid);
    _myItems = FirestoreService.itemsByOwner(uid);
    _reviews = FirestoreService.reviewsFor(uid);
    _isAdmin = FirestoreService.isAdminStream(uid);
  }

  Future<void> _changePhoto() async {
    try {
      final data = await ImageService.pickWithChooser(
        context,
        maxDimension: 400,
      );
      if (data == null) return;
      await FirestoreService.updateProfile(AuthService.uid, photo: data);
      if (mounted) showSnack(context, 'เปลี่ยนรูปโปรไฟล์แล้ว');
    } catch (e) {
      if (mounted) showSnack(context, 'เปลี่ยนรูปไม่สำเร็จ: $e', error: true);
    }
  }

  Future<void> _editName(AppUser me) async {
    final controller = TextEditingController(text: me.name);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('แก้ไขชื่อที่แสดง'),
        content: TextField(
          controller: controller,
          maxLength: 40,
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('ยกเลิก'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(90, 44)),
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('บันทึก'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.length < 2) return;
    await FirestoreService.updateProfile(AuthService.uid, name: name);
    await AuthService.currentUser?.updateDisplayName(name);
    if (mounted) showSnack(context, 'บันทึกชื่อแล้ว');
  }

  Future<void> _deleteAccount() async {
    final google = AccountService.usesGoogle;
    final password = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(
          Icons.delete_forever_rounded,
          color: AppColors.danger,
          size: 40,
        ),
        title: const Text('ลบบัญชีถาวร?'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'ระบบจะลบโปรไฟล์ ของที่ลงไว้ การแจ้งเตือน และคำขอที่ยังรออนุมัติ '
                'ส่วนประวัติการยืม-คืนที่เสร็จแล้ว (แชท รูปหลักฐาน รีวิว) จะยังเก็บไว้ '
                'เพราะเป็นหลักฐานของอีกฝ่าย\n\nลบแล้วกู้คืนไม่ได้',
              ),
              const SizedBox(height: 12),
              if (google)
                const Text(
                  'ระบบจะให้ยืนยันตัวตนด้วยบัญชี Google อีกครั้ง',
                  style: TextStyle(fontSize: 13, color: AppColors.textMuted),
                )
              else
                TextField(
                  controller: password,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'ยืนยันด้วยรหัสผ่าน',
                    prefixIcon: Icon(Icons.lock_outline),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('ยกเลิก'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(110, 44),
              backgroundColor: AppColors.danger,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('ลบบัญชี'),
          ),
        ],
      ),
    );
    final pass = password.text;
    password.dispose();
    if (ok != true || !mounted) return;
    showSnack(context, 'กำลังลบบัญชี...');
    try {
      await AccountService.deleteAccount(password: pass);
    } on AccountDeletionBlocked catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } catch (e) {
      if (mounted) showSnack(context, AuthService.errorMessage(e), error: true);
    }
  }

  Future<void> _logout() async {
    final ok = await confirmDialog(
      context,
      title: 'ออกจากระบบ?',
      message: 'การแจ้งเตือนวันคืนของในเครื่องนี้จะถูกยกเลิก',
      confirmText: 'ออกจากระบบ',
      danger: true,
    );
    if (!ok) return;
    await NotificationService.cancelAll();
    await AuthService.signOut();
  }

  void _showBlocked(AppUser me) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.5,
        builder: (ctx, scroll) => StreamBuilder<AppUser>(
          stream: FirestoreService.userStream(me.id),
          builder: (ctx, snap) {
            final blocked = snap.data?.blocked ?? me.blocked;
            if (blocked.isEmpty) {
              return const EmptyState(
                icon: Icons.verified_user_outlined,
                title: 'ไม่มีผู้ใช้ที่ถูกบล็อก',
              );
            }
            return ListView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: [
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                    'ผู้ใช้ที่ถูกบล็อก',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                ),
                ...blocked.map(
                  (id) => FutureBuilder<AppUser>(
                    future: FirestoreService.getUser(id),
                    builder: (ctx, us) {
                      final u = us.data ?? AppUser.unknown(id);
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: UserAvatar(photo: u.photo, name: u.name),
                        title: Text(u.name),
                        trailing: TextButton(
                          onPressed: () =>
                              FirestoreService.unblockUser(me.id, id),
                          child: const Text('เลิกบล็อก'),
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AppUser>(
      stream: _me,
      builder: (context, snap) {
        if (snap.hasError) return Scaffold(body: ErrorView(error: snap.error));
        final me = snap.data;
        if (me == null) return const Scaffold(body: LoadingView());
        return Scaffold(
          body: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: ProfileHeader(
                  user: me,
                  includeTopInset: true,
                  onAvatarTap: _changePhoto,
                  trailing: IconButton(
                    tooltip: 'แก้ไขชื่อ',
                    color: Colors.white,
                    icon: const Icon(Icons.edit_rounded),
                    onPressed: () => _editName(me),
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                sliver: SliverToBoxAdapter(child: StatsRow(user: me)),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverToBoxAdapter(
                  child: SectionTitle(
                    'ของของฉัน',
                    trailing: TextButton.icon(
                      onPressed: () async {
                        if (!await ensureEmailVerified(context)) return;
                        if (!context.mounted) return;
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const ItemFormScreen(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('เพิ่ม'),
                    ),
                  ),
                ),
              ),
              StreamBuilder<List<Item>>(
                stream: _myItems,
                builder: (context, s) {
                  final items = s.data;
                  if (items == null) {
                    return const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: LoadingView(),
                      ),
                    );
                  }
                  if (items.isEmpty) {
                    return const SliverToBoxAdapter(
                      child: Card(
                        margin: EdgeInsets.symmetric(horizontal: 16),
                        child: Padding(
                          padding: EdgeInsets.all(20),
                          child: Text(
                            'ยังไม่ได้ลงของให้ยืม ลองลงของที่ไม่ค่อยได้ใช้ดูสิ',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppColors.textMuted),
                          ),
                        ),
                      ),
                    );
                  }
                  return SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    sliver: SliverList.separated(
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, i) {
                        final item = items[i];
                        return ItemListTile(
                          item: item,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ItemDetailScreen(itemId: item.id),
                            ),
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.edit_outlined),
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => ItemFormScreen(item: item),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
              const SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverToBoxAdapter(
                  child: SectionTitle('รีวิวที่ได้รับ'),
                ),
              ),
              StreamBuilder<List<Review>>(
                stream: _reviews,
                builder: (context, s) {
                  final reviews = s.data ?? [];
                  if (reviews.isEmpty) {
                    return const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: 20),
                        child: Text(
                          'ยังไม่มีรีวิว',
                          style: TextStyle(color: AppColors.textMuted),
                        ),
                      ),
                    );
                  }
                  return SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    sliver: SliverList.separated(
                      itemCount: reviews.length > 5 ? 5 : reviews.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, i) =>
                          ReviewTile(review: reviews[i]),
                    ),
                  );
                },
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverToBoxAdapter(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              UserProfileScreen(userId: me.id, initialTab: 1),
                        ),
                      ),
                      child: const Text('ดูรีวิวทั้งหมด'),
                    ),
                  ),
                ),
              ),
              const SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverToBoxAdapter(child: SectionTitle('การตั้งค่า')),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                sliver: SliverToBoxAdapter(
                  child: Card(
                    child: Column(
                      children: [
                        StreamBuilder<bool>(
                          stream: _isAdmin,
                          builder: (context, s) {
                            if (s.data != true) return const SizedBox.shrink();
                            return Column(
                              children: [
                                ListTile(
                                  leading: const Icon(
                                    Icons.admin_panel_settings_rounded,
                                    color: AppColors.primary,
                                  ),
                                  title: const Text(
                                    'แผงผู้ดูแลระบบ',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: const Text(
                                    'จัดการรายงาน ผู้ใช้ และรายการของ',
                                  ),
                                  trailing: const Icon(
                                    Icons.chevron_right_rounded,
                                  ),
                                  onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => const AdminScreen(),
                                    ),
                                  ),
                                ),
                                const Divider(height: 1),
                              ],
                            );
                          },
                        ),
                        ListTile(
                          leading: const Icon(Icons.block_rounded),
                          title: const Text('ผู้ใช้ที่ถูกบล็อก'),
                          trailing: Text('${me.blocked.length}'),
                          onTap: () => _showBlocked(me),
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: const Icon(Icons.email_outlined),
                          title: const Text('บัญชี'),
                          subtitle: Text(AuthService.currentUser?.email ?? '-'),
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: const Icon(
                            Icons.logout_rounded,
                            color: AppColors.danger,
                          ),
                          title: const Text(
                            'ออกจากระบบ',
                            style: TextStyle(color: AppColors.danger),
                          ),
                          onTap: _logout,
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: const Icon(Icons.privacy_tip_outlined),
                          title: const Text('นโยบายความเป็นส่วนตัว'),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => PrivacyPolicyScreen.open(context),
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: const Icon(
                            Icons.delete_forever_rounded,
                            color: AppColors.danger,
                          ),
                          title: const Text(
                            'ลบบัญชี',
                            style: TextStyle(color: AppColors.danger),
                          ),
                          onTap: _deleteAccount,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
