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
import '../../widgets/item_card.dart';
import '../items/item_detail_screen.dart';
import 'location_picker_screen.dart';

class NearbyMapScreen extends StatefulWidget {
  const NearbyMapScreen({super.key});

  @override
  State<NearbyMapScreen> createState() => _NearbyMapScreenState();
}

class _NearbyMapScreenState extends State<NearbyMapScreen> {
  static const _fallback = LatLng(13.7563, 100.5018);
  final _mapController = MapController();
  StreamSubscription<List<Item>>? _itemsSub;
  StreamSubscription<AppUser>? _meSub;
  List<Item> _items = [];
  AppUser? _me;
  LatLng? _myPos;
  String? _locationError;
  bool _loading = true;
  double _radiusKm = 10;
  bool _mapReady = false;

  @override
  void initState() {
    super.initState();
    _itemsSub = FirestoreService.itemsStream().listen(
      (items) => setState(() => _items = items),
    );
    _meSub = FirestoreService.userStream(
      AuthService.uid,
    ).listen((u) => setState(() => _me = u));
    LocationService.current.addListener(_onLocationChanged);
    final known = LocationService.current.value;
    if (known != null) {
      _myPos = LatLng(known.latitude, known.longitude);
      _loading = false;
    } else {
      _locate();
    }
  }

  @override
  void dispose() {
    _itemsSub?.cancel();
    _meSub?.cancel();
    LocationService.current.removeListener(_onLocationChanged);
    super.dispose();
  }

  void _onLocationChanged() {
    final p = LocationService.current.value;
    if (p == null || !mounted) return;
    final pos = LatLng(p.latitude, p.longitude);
    setState(() {
      _myPos = pos;
      _locationError = null;
    });
    if (_mapReady) _mapController.move(pos, 13);
  }

  Future<void> _locate() async {
    setState(() {
      _loading = true;
      _locationError = null;
    });
    try {
      await LocationService.currentPosition(forceRefresh: true);
    } catch (e) {
      if (!mounted) return;
      if (_myPos == null) {
        setState(() => _locationError = e.toString());
      } else {
        showSnack(context, '$e', error: true);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickManual() async {
    final picked = await LocationPickerScreen.open(
      context,
      title: 'ปักหมุดตำแหน่งของฉัน',
      coarse: false,
      initial: _myPos,
      confirmText: 'ค้นหาของรอบจุดนี้',
    );
    if (picked != null) {
      LocationService.setManual(picked.latitude, picked.longitude);
    }
  }

  List<({Item item, double distance})> _nearby() {
    final me = _myPos;
    if (me == null) return [];
    final blocked = _me?.blocked.toSet() ?? <String>{};
    final list = <({Item item, double distance})>[];
    for (final i in _items) {
      if (!i.hasLocation) continue;
      if (i.ownerId == AuthService.uid) continue;
      if (i.hidden) continue;
      if (blocked.contains(i.ownerId)) continue;
      final d = LocationService.distance(
        me.latitude,
        me.longitude,
        i.lat!,
        i.lng!,
      );
      if (d <= _radiusKm * 1000) list.add((item: i, distance: d));
    }
    list.sort((a, b) => a.distance.compareTo(b.distance));
    return list;
  }

  void _openItem(Item item) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ItemDetailScreen(itemId: item.id)),
    );
  }

  void _showItemPreview(Item item, double distance) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: ItemListTile(
            item: item,
            distance: distance,
            onTap: () {
              Navigator.pop(ctx);
              _openItem(item);
            },
            trailing: const Icon(Icons.chevron_right_rounded),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final nearby = _nearby();
    final center = _myPos ?? _fallback;
    return Scaffold(
      appBar: AppBar(
        title: const Text('ของใกล้ฉัน'),
        actions: [
          PopupMenuButton<double>(
            tooltip: 'รัศมีค้นหา',
            initialValue: _radiusKm,
            onSelected: (v) => setState(() => _radiusKm = v),
            itemBuilder: (_) => const [1.0, 3.0, 5.0, 10.0, 25.0, 50.0]
                .map(
                  (v) => PopupMenuItem(
                    value: v,
                    child: Text('ภายใน ${v.toStringAsFixed(0)} กม.'),
                  ),
                )
                .toList(),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Chip(
                avatar: const Icon(Icons.radar_rounded, size: 18),
                label: Text('${_radiusKm.toStringAsFixed(0)} กม.'),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            flex: 5,
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: center,
                    initialZoom: 13,
                    onMapReady: () {
                      _mapReady = true;
                      if (_myPos != null) _mapController.move(_myPos!, 13);
                    },
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.yumkandai.yum_kan_dai',
                    ),
                    if (_myPos != null)
                      CircleLayer(
                        circles: [
                          CircleMarker(
                            point: _myPos!,
                            radius: _radiusKm * 1000,
                            useRadiusInMeter: true,
                            color: AppColors.primary.withValues(alpha: 0.06),
                            borderColor: AppColors.primary.withValues(
                              alpha: 0.4,
                            ),
                            borderStrokeWidth: 1.5,
                          ),
                        ],
                      ),
                    MarkerLayer(
                      markers: [
                        ...nearby.map(
                          (n) => Marker(
                            point: LatLng(n.item.lat!, n.item.lng!),
                            width: 52,
                            height: 52,
                            child: GestureDetector(
                              onTap: () => _showItemPreview(n.item, n.distance),
                              child: _ItemPin(item: n.item),
                            ),
                          ),
                        ),
                        if (_myPos != null)
                          Marker(
                            point: _myPos!,
                            width: 26,
                            height: 26,
                            child: Container(
                              decoration: BoxDecoration(
                                color: AppColors.info,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 4,
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Colors.black26,
                                    blurRadius: 6,
                                  ),
                                ],
                              ),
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
                  right: 12,
                  bottom: 36,
                  child: Column(
                    children: [
                      FloatingActionButton.small(
                        heroTag: 'pin-manual',
                        tooltip: 'ปักหมุดตำแหน่งเอง',
                        onPressed: _pickManual,
                        child: const Icon(Icons.push_pin_rounded),
                      ),
                      const SizedBox(height: 8),
                      FloatingActionButton.small(
                        heroTag: 'locate',
                        tooltip: 'ใช้ GPS',
                        onPressed: _loading ? null : _locate,
                        child: _loading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.my_location_rounded),
                      ),
                    ],
                  ),
                ),
                if (LocationService.isManual && _myPos != null)
                  Positioned(
                    left: 12,
                    top: 12,
                    child: Chip(
                      avatar: const Icon(Icons.push_pin_rounded, size: 16),
                      label: const Text('ตำแหน่งที่ปักหมุดเอง'),
                      backgroundColor: AppColors.surfaceSolid,
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            flex: 4,
            child: Container(
              decoration: const BoxDecoration(
                color: Color(0xB3FFFFFF),
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: _buildList(nearby),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildList(List<({Item item, double distance})> nearby) {
    if (_locationError != null) {
      return EmptyState(
        icon: Icons.location_off_rounded,
        title: 'ไม่สามารถระบุตำแหน่งของคุณได้',
        subtitle: '$_locationError\nหรือปักหมุดตำแหน่งของคุณบนแผนที่แทน',
        action: Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: _pickManual,
              icon: const Icon(Icons.push_pin_rounded),
              label: const Text('ปักหมุดเอง'),
            ),
            if (LocationService.canOpenSettings) ...[
              OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                onPressed: LocationService.openSettings,
                child: const Text('เปิดการตั้งค่า'),
              ),
            ],
            OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: _locate,
              child: const Text('ลอง GPS อีกครั้ง'),
            ),
          ],
        ),
      );
    }
    if (_myPos == null) return const LoadingView();
    if (nearby.isEmpty) {
      return EmptyState(
        icon: Icons.travel_explore_rounded,
        title: 'ยังไม่มีของในรัศมี ${_radiusKm.toStringAsFixed(0)} กม.',
        subtitle: 'ลองขยายรัศมีค้นหา หรือชวนเพื่อนบ้านมาลงของ',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      itemCount: nearby.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        if (i == 0) {
          return Text(
            'พบ ${nearby.length} รายการ เรียงจากใกล้ไปไกล',
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: AppColors.textMuted,
            ),
          );
        }
        final n = nearby[i - 1];
        return ItemListTile(
          item: n.item,
          distance: n.distance,
          onTap: () {
            _mapController.move(LatLng(n.item.lat!, n.item.lng!), 15);
            _openItem(n.item);
          },
          trailing: Text(
            formatDistance(n.distance),
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: AppColors.primaryDark,
            ),
          ),
        );
      },
    );
  }
}

class _ItemPin extends StatelessWidget {
  final Item item;
  const _ItemPin({required this.item});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: item.isAvailable ? AppColors.sky : AppColors.textMuted,
        shape: BoxShape.circle,
        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 6)],
      ),
      child: ClipOval(
        child: Base64Image(
          data: item.imageBase64,
          placeholderIcon: categoryIcon(item.category),
        ),
      ),
    );
  }
}
