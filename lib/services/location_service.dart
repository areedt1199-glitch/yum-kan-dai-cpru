import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../utils/constants.dart';

class LocationException implements Exception {
  final String message;
  LocationException(this.message);
  @override
  String toString() => message;
}

class LocationService {
  /// ตำแหน่งล่าสุดของผู้ใช้ (จาก GPS หรือจากการปักหมุดเอง) ทุกหน้าจอฟังค่านี้
  static final ValueNotifier<Position?> current = ValueNotifier(null);
  static bool _isManual = false;
  static DateTime? _cachedAt;

  static bool get isManual => _isManual;

  static void setManual(double lat, double lng) {
    _isManual = true;
    _cachedAt = DateTime.now();
    current.value = Position(
      latitude: lat,
      longitude: lng,
      timestamp: DateTime.now(),
      accuracy: 1000,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );
  }

  static Future<Position> currentPosition({bool forceRefresh = false}) async {
    final cached = current.value;
    if (!forceRefresh &&
        cached != null &&
        (_isManual ||
            (_cachedAt != null &&
                DateTime.now().difference(_cachedAt!).inMinutes < 5))) {
      return cached;
    }
    final enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) {
      throw LocationException(
        kIsWeb
            ? 'เบราว์เซอร์นี้ไม่รองรับการระบุตำแหน่ง'
            : 'กรุณาเปิด GPS / บริการตำแหน่งของเครื่อง',
      );
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw LocationException('ไม่ได้รับอนุญาตให้เข้าถึงตำแหน่ง');
    }
    if (permission == LocationPermission.deniedForever) {
      throw LocationException(
        kIsWeb
            ? 'เบราว์เซอร์ปิดสิทธิ์ตำแหน่งไว้ กดรูปแม่กุญแจที่แถบที่อยู่เพื่ออนุญาต'
            : 'การเข้าถึงตำแหน่งถูกปิดถาวร กรุณาเปิดในการตั้งค่าแอพ',
      );
    }
    final pos = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.low,
        timeLimit: Duration(seconds: 20),
      ),
    );
    _isManual = false;
    _cachedAt = DateTime.now();
    current.value = pos;
    return pos;
  }

  static Future<({double lat, double lng})> roughPosition() async {
    final pos = await currentPosition(forceRefresh: true);
    return (
      lat: roughCoordinate(pos.latitude),
      lng: roughCoordinate(pos.longitude),
    );
  }

  static double distance(double lat1, double lng1, double lat2, double lng2) {
    return Geolocator.distanceBetween(lat1, lng1, lat2, lng2);
  }

  static bool get canOpenSettings => !kIsWeb;

  static Future<void> openSettings() async {
    if (!canOpenSettings) return;
    await Geolocator.openAppSettings();
  }
}
