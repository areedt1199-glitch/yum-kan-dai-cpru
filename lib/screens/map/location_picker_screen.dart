import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../services/location_service.dart';
import '../../theme.dart';
import '../../utils/constants.dart';

class LocationPickerScreen extends StatefulWidget {
  final LatLng? initial;
  final String title;
  final String confirmText;

  /// true = ตำแหน่งที่จะบันทึกลงระบบ (ปัดเป็นพิกัดคร่าว ๆ และแสดงวงกลม)
  /// false = ตำแหน่งของผู้ใช้เองไว้คำนวณระยะทางในเครื่อง ไม่ปัด ไม่บันทึก
  final bool coarse;

  /// ข้อความอธิบายใต้พิกัด (ถ้าไม่ระบุ ใช้ข้อความตามโหมด coarse)
  final String? note;

  const LocationPickerScreen({
    super.key,
    this.initial,
    this.title = 'ปักหมุดตำแหน่ง',
    this.confirmText = 'ใช้ตำแหน่งนี้',
    this.coarse = true,
    this.note,
  });

  static Future<LatLng?> open(
    BuildContext context, {
    LatLng? initial,
    String title = 'ปักหมุดตำแหน่ง',
    String confirmText = 'ใช้ตำแหน่งนี้',
    bool coarse = true,
    String? note,
  }) {
    return Navigator.of(context).push<LatLng>(
      MaterialPageRoute(
        builder: (_) => LocationPickerScreen(
          initial: initial,
          title: title,
          confirmText: confirmText,
          coarse: coarse,
          note: note,
        ),
      ),
    );
  }

  @override
  State<LocationPickerScreen> createState() => _LocationPickerScreenState();
}

class _LocationPickerScreenState extends State<LocationPickerScreen> {
  static const _fallback = LatLng(13.7563, 100.5018);
  final _mapController = MapController();
  late LatLng _center;
  bool _dragging = false;
  bool _locating = false;

  LatLng get _rough => LatLng(
    roughCoordinate(_center.latitude),
    roughCoordinate(_center.longitude),
  );

  @override
  void initState() {
    super.initState();
    final current = LocationService.current.value;
    _center =
        widget.initial ??
        (current != null
            ? LatLng(current.latitude, current.longitude)
            : _fallback);
  }

  Future<void> _useGps() async {
    setState(() => _locating = true);
    try {
      final p = await LocationService.currentPosition(forceRefresh: true);
      final pos = LatLng(p.latitude, p.longitude);
      _mapController.move(pos, 16);
      setState(() => _center = pos);
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _center,
              initialZoom: widget.initial != null ? 15 : 13,
              onPositionChanged: (camera, hasGesture) {
                setState(() {
                  _center = camera.center;
                  _dragging = hasGesture;
                });
              },
              onMapEvent: (event) {
                if (event is MapEventMoveEnd ||
                    event is MapEventFlingAnimationEnd) {
                  setState(() => _dragging = false);
                }
              },
              onTap: (_, point) {
                _mapController.move(point, _mapController.camera.zoom);
                setState(() => _center = point);
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.yumkandai.yum_kan_dai',
              ),
              if (widget.coarse)
                CircleLayer(
                  circles: [
                    CircleMarker(
                      point: _rough,
                      radius: 600,
                      useRadiusInMeter: true,
                      color: AppColors.primary.withValues(alpha: 0.12),
                      borderColor: AppColors.primary.withValues(alpha: 0.6),
                      borderStrokeWidth: 1.5,
                    ),
                    CircleMarker(
                      point: _rough,
                      radius: 6,
                      color: AppColors.primary,
                      borderColor: Colors.white,
                      borderStrokeWidth: 2,
                    ),
                  ],
                ),
              const SimpleAttributionWidget(
                source: Text('OpenStreetMap contributors'),
              ),
            ],
          ),
          IgnorePointer(
            child: Center(
              child: AnimatedSlide(
                duration: const Duration(milliseconds: 150),
                offset: Offset(0, _dragging ? -0.75 : -0.5),
                child: const Icon(
                  Icons.location_on_rounded,
                  size: 52,
                  color: AppColors.danger,
                  shadows: [Shadow(color: Colors.black38, blurRadius: 8)],
                ),
              ),
            ),
          ),
          Positioned(
            top: 12,
            left: 12,
            right: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.surfaceSolid.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: const Row(
                children: [
                  Icon(Icons.touch_app_rounded, color: AppColors.primary),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'เลื่อนแผนที่ให้หมุดอยู่ตรงตำแหน่ง หรือแตะจุดบนแผนที่',
                      style: TextStyle(fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            right: 16,
            bottom: 190,
            child: FloatingActionButton.small(
              heroTag: 'picker-gps',
              tooltip: 'ตำแหน่งปัจจุบัน',
              onPressed: _locating ? null : _useGps,
              child: _locating
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.my_location_rounded),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              child: Container(
                margin: const EdgeInsets.all(12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surfaceSolid,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.place_rounded,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${_center.latitude.toStringAsFixed(4)}, '
                            '${_center.longitude.toStringAsFixed(4)}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.note ??
                          (widget.coarse
                              ? 'เพื่อความเป็นส่วนตัว คนอื่นจะเห็นแค่วงกลมสีเขียว '
                                    '(รัศมี ~1 กม.) ไม่เห็นตำแหน่งหมุดจริง '
                                    'วงกลมจึงอาจไม่อยู่ตรงกลางหมุด'
                              : 'ใช้คำนวณระยะทางในเครื่องนี้เท่านั้น '
                                    'ไม่บันทึกและไม่แสดงให้คนอื่นเห็น'),
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () => Navigator.pop(context, _center),
                      icon: const Icon(Icons.check_rounded),
                      label: Text(widget.confirmText),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
