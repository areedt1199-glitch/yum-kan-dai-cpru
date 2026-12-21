import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../models/app_user.dart';
import '../../models/item.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../services/location_service.dart';
import '../../theme.dart';
import '../../utils/constants.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/item_card.dart';
import '../../widgets/user_avatar.dart';
import '../map/location_picker_screen.dart';
import 'item_detail_screen.dart';
import '../../widgets/verify_email.dart';
import '../notifications/notifications_screen.dart';

enum SortMode { newest, nearest }

class ItemListScreen extends StatefulWidget {
  const ItemListScreen({super.key});

  @override
  State<ItemListScreen> createState() => _ItemListScreenState();
}

class _ItemListScreenState extends State<ItemListScreen> {
  final _search = TextEditingController();
  StreamSubscription<List<Item>>? _itemsSub;
  StreamSubscription<AppUser>? _meSub;
  List<Item>? _items;
  Object? _error;
  AppUser? _me;
  Position? _position;
  String _query = '';
  String? _category;
  final Set<String> _tags = {};
  SortMode _sort = SortMode.newest;
  bool _onlyAvailable = false;

  @override
  void initState() {
    super.initState();
    _itemsSub = FirestoreService.itemsStream().listen(
      (items) => setState(() {
        _items = items;
        _error = null;
      }),
      onError: (Object e) => setState(() => _error = e),
    );
    _meSub = FirestoreService.userStream(
      AuthService.uid,
    ).listen((u) => setState(() => _me = u));
    _position = LocationService.current.value;
    LocationService.current.addListener(_onLocationChanged);
    _loadLocation();
  }

  void _onLocationChanged() {
    if (mounted) setState(() => _position = LocationService.current.value);
  }

  Future<void> _pickLocation() async {
    final p = _position;
    final picked = await LocationPickerScreen.open(
      context,
      title: 'ปักหมุดตำแหน่งของฉัน',
      coarse: false,
      initial: p == null ? null : LatLng(p.latitude, p.longitude),
    );
    if (picked != null) {
      LocationService.setManual(picked.latitude, picked.longitude);
      setState(() => _sort = SortMode.nearest);
    }
  }

  Future<void> _loadLocation({bool showError = false}) async {
    try {
      final pos = await LocationService.currentPosition(
        forceRefresh: showError,
      );
      if (mounted) setState(() => _position = pos);
    } catch (e) {
      if (showError && mounted) showSnack(context, '$e', error: true);
    }
  }

  @override
  void dispose() {
    _itemsSub?.cancel();
    _meSub?.cancel();
    LocationService.current.removeListener(_onLocationChanged);
    _search.dispose();
    super.dispose();
  }

  double? _distanceTo(Item item) {
    final p = _position;
    if (p == null || !item.hasLocation) return null;
    return LocationService.distance(
      p.latitude,
      p.longitude,
      item.lat!,
      item.lng!,
    );
  }

  List<Item> _visibleItems() {
    final me = _me;
    final blocked = me?.blocked.toSet() ?? <String>{};
    final list = (_items ?? []).where((i) {
      if (i.ownerId == AuthService.uid) return false;
      if (i.hidden) return false;
      if (blocked.contains(i.ownerId)) return false;
      if (_onlyAvailable && !i.isAvailable) return false;
      if (_category != null && i.category != _category) return false;
      if (_tags.isNotEmpty && !_tags.every(i.tags.contains)) return false;
      return i.matchesQuery(_query.trim());
    }).toList();
    if (_sort == SortMode.nearest) {
      list.sort((a, b) {
        final da = _distanceTo(a) ?? double.infinity;
        final db = _distanceTo(b) ?? double.infinity;
        return da.compareTo(db);
      });
    }
    return list;
  }

  List<String> _popularTags() {
    final counts = <String, int>{};
    for (final i in _items ?? <Item>[]) {
      if (i.ownerId == AuthService.uid || i.hidden) continue;
      for (final t in i.tags) {
        counts[t] = (counts[t] ?? 0) + 1;
      }
    }
    final sorted = counts.keys.toList()
      ..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    final top = sorted.take(15).toList();
    for (final t in _tags) {
      if (!top.contains(t)) top.insert(0, t);
    }
    return top;
  }

  void _openSortSheet() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'เรียงลำดับและตัวกรอง',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 12),
                SegmentedButton<SortMode>(
                  segments: const [
                    ButtonSegment(
                      value: SortMode.newest,
                      icon: Icon(Icons.schedule_rounded),
                      label: Text('ใหม่ล่าสุด'),
                    ),
                    ButtonSegment(
                      value: SortMode.nearest,
                      icon: Icon(Icons.near_me_rounded),
                      label: Text('ใกล้ที่สุด'),
                    ),
                  ],
                  selected: {_sort},
                  onSelectionChanged: (s) {
                    setState(() => _sort = s.first);
                    setSheet(() {});
                    if (s.first == SortMode.nearest && _position == null) {
                      _loadLocation(showError: true);
                    }
                  },
                ),
                const SizedBox(height: 8),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    LocationService.isManual
                        ? Icons.push_pin_rounded
                        : Icons.my_location_rounded,
                    color: AppColors.primary,
                  ),
                  title: const Text('ตำแหน่งของฉัน'),
                  subtitle: Text(
                    _position == null
                        ? 'ยังไม่ทราบตำแหน่ง'
                        : LocationService.isManual
                        ? 'ปักหมุดเอง'
                        : 'จาก GPS',
                  ),
                  trailing: TextButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _pickLocation();
                    },
                    icon: const Icon(Icons.push_pin_outlined),
                    label: const Text('ปักหมุดเอง'),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('แสดงเฉพาะของที่ว่างให้ยืม'),
                  value: _onlyAvailable,
                  onChanged: (v) {
                    setState(() => _onlyAvailable = v);
                    setSheet(() {});
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final me = _me;
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () => _loadLocation(showError: true),
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'สวัสดี ${me?.name ?? ''}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: AppColors.textMuted),
                          ),
                          const GradientText(
                            'วันนี้อยากยืมอะไร?',
                            style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const NotificationBell(),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.all(2.5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: AppColors.gradient,
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.blue.withValues(alpha: 0.5),
                            blurRadius: 16,
                          ),
                        ],
                      ),
                      child: UserAvatar(
                        photo: me?.photo ?? '',
                        name: me?.name ?? '',
                        radius: 23,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SliverToBoxAdapter(child: VerifyEmailBanner()),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _search,
                        onChanged: (v) => setState(() => _query = v),
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: 'ค้นหาชื่อของ รายละเอียด หรือแท็ก',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: _query.isEmpty
                              ? null
                              : IconButton(
                                  icon: const Icon(Icons.close_rounded),
                                  onPressed: () {
                                    _search.clear();
                                    setState(() => _query = '');
                                  },
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      onPressed: _openSortSheet,
                      icon: Badge(
                        isLabelVisible:
                            _sort == SortMode.nearest || _onlyAvailable,
                        smallSize: 8,
                        child: const Icon(Icons.tune_rounded),
                      ),
                      style: IconButton.styleFrom(
                        minimumSize: const Size(52, 52),
                        backgroundColor: AppColors.surface,
                        foregroundColor: AppColors.text,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: const BorderSide(color: AppColors.border),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 50,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: const Text('ทั้งหมด'),
                        selected: _category == null,
                        onSelected: (_) => setState(() => _category = null),
                      ),
                    ),
                    ...kCategories.map(
                      (c) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          avatar: Icon(c.icon, size: 16),
                          label: Text(c.name),
                          selected: _category == c.name,
                          onSelected: (sel) =>
                              setState(() => _category = sel ? c.name : null),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Builder(
                builder: (context) {
                  final tags = _popularTags();
                  if (tags.isEmpty) return const SizedBox.shrink();
                  return SizedBox(
                    height: 44,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      children: tags
                          .map(
                            (t) => Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: FilterChip(
                                visualDensity: VisualDensity.compact,
                                label: Text('#$t'),
                                selected: _tags.contains(t),
                                onSelected: (sel) => setState(() {
                                  if (sel) {
                                    _tags.add(t);
                                  } else {
                                    _tags.remove(t);
                                  }
                                }),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  );
                },
              ),
            ),
            ..._buildBody(),
            const SliverToBoxAdapter(child: SizedBox(height: 90)),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildBody() {
    if (_error != null) {
      return [SliverFillRemaining(child: ErrorView(error: _error))];
    }
    if (_items == null) {
      return [const SliverFillRemaining(child: LoadingView())];
    }
    final items = _visibleItems();
    if (items.isEmpty) {
      return [
        const SliverFillRemaining(
          hasScrollBody: false,
          child: EmptyState(
            icon: Icons.search_off_rounded,
            title: 'ไม่พบของที่ตรงกับเงื่อนไข',
            subtitle: 'ลองเปลี่ยนคำค้นหา หมวดหมู่ หรือแท็ก',
          ),
        ),
      ];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        sliver: SliverToBoxAdapter(
          child: Text(
            'พบ ${items.length} รายการ'
            '${_sort == SortMode.nearest ? ' • เรียงตามระยะทาง' : ''}',
            style: const TextStyle(color: AppColors.textMuted),
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.all(16),
        sliver: SliverGrid(
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 220,
            mainAxisSpacing: 14,
            crossAxisSpacing: 14,
            childAspectRatio: 0.72,
          ),
          delegate: SliverChildBuilderDelegate((context, i) {
            final item = items[i];
            return ItemCard(
              item: item,
              distance: _distanceTo(item),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ItemDetailScreen(itemId: item.id),
                ),
              ),
            );
          }, childCount: items.length),
        ),
      ),
    ];
  }
}
