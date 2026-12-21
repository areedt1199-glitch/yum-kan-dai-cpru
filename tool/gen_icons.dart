// สร้างไอคอนแอพ "ยืมกันได้": พื้นไล่สีฟ้า + กล่องพัสดุ + ลูกศรวนยืม-คืน
// รัน: dart run tool/gen_icons.dart
import 'dart:io';
import 'dart:math';

import 'package:image/image.dart' as img;

const _size = 1024;
const _ss = 3; // supersampling ต่อแกน เพื่อขอบเนียน

const _topLeft = (0x56, 0xCC, 0xF2);
const _bottomRight = (0x1F, 0x6F, 0xE0);
const _tape = (0x2F, 0x80, 0xED);

double _deg(double d) => d * pi / 180;

class _Shape {
  final double scale; // ขนาดสัญลักษณ์ (maskable ต้องเล็กลงให้อยู่ใน safe zone)
  final double corner; // มุมโค้งของพื้นหลัง (0 = สี่เหลี่ยมเต็ม)
  const _Shape(this.scale, this.corner);

  bool _inRoundRect(
    double x,
    double y,
    double cx,
    double cy,
    double hw,
    double hh,
    double r,
  ) {
    final dx = (x - cx).abs() - (hw - r);
    final dy = (y - cy).abs() - (hh - r);
    if (dx <= 0 && dy <= 0) return true;
    if (dx <= 0) return dy <= r;
    if (dy <= 0) return dx <= r;
    return dx * dx + dy * dy <= r * r;
  }

  bool _inTriangle(double px, double py, List<(double, double)> t) {
    double sign((double, double) a, (double, double) b, (double, double) c) =>
        (a.$1 - c.$1) * (b.$2 - c.$2) - (b.$1 - c.$1) * (a.$2 - c.$2);
    final p = (px, py);
    final d1 = sign(p, t[0], t[1]);
    final d2 = sign(p, t[1], t[2]);
    final d3 = sign(p, t[2], t[0]);
    final neg = d1 < 0 || d2 < 0 || d3 < 0;
    final pos = d1 > 0 || d2 > 0 || d3 > 0;
    return !(neg && pos);
  }

  // ลูกศรโค้ง: วงแหวนช่วงมุม + หัวลูกศรที่ปลาย
  bool _inArrow(double x, double y, double from, double to) {
    const cx = 0.5, cy = 0.5;
    final r = 0.30 * scale;
    final w = 0.062 * scale;
    final dx = x - cx, dy = y - cy;
    final d = sqrt(dx * dx + dy * dy);
    var a = atan2(dy, dx);
    if (a < 0) a += 2 * pi;
    final inRing = (d - r).abs() <= w / 2;
    if (inRing && a >= _deg(from) && a <= _deg(to)) return true;
    // หัวลูกศรที่มุม to ชี้ไปตามทิศหมุน
    final t = _deg(to);
    final px = cx + r * cos(t), py = cy + r * sin(t);
    final tx = -sin(t), ty = cos(t); // ทิศสัมผัส
    final nx = cos(t), ny = sin(t); // ทิศรัศมี
    final head = 0.085 * scale;
    final tri = [
      (px + tx * head * 1.15, py + ty * head * 1.15),
      (px + nx * head, py + ny * head),
      (px - nx * head, py - ny * head),
    ];
    return _inTriangle(x, y, tri);
  }

  /// สีที่จุด (x, y) ในพิกัด 0..1 คืนค่า (r, g, b, a)
  (int, int, int, int) color(double x, double y) {
    if (corner > 0 && !_inRoundRect(x, y, 0.5, 0.5, 0.5, 0.5, corner)) {
      return (0, 0, 0, 0);
    }
    // กล่องพัสดุตรงกลาง
    final box = 0.135 * scale;
    final inBox = _inRoundRect(x, y, 0.5, 0.52, box, box * 0.92, 0.035 * scale);
    if (inBox) {
      final lidLine = (y - (0.52 - box * 0.25)).abs() < 0.018 * scale;
      final tape = (x - 0.5).abs() < 0.022 * scale && y < 0.52 - box * 0.25;
      if (lidLine || tape) return (_tape.$1, _tape.$2, _tape.$3, 255);
      return (255, 255, 255, 255);
    }
    if (_inArrow(x, y, 200, 318) || _inArrow(x, y, 20, 138)) {
      return (255, 255, 255, 255);
    }
    // พื้นไล่สีทแยงมุม + แสงอ่อนมุมบนซ้าย
    final t = ((x + y) / 2).clamp(0.0, 1.0);
    int mix(int a, int b) => (a + (b - a) * t).round();
    var r = mix(_topLeft.$1, _bottomRight.$1);
    var g = mix(_topLeft.$2, _bottomRight.$2);
    var b = mix(_topLeft.$3, _bottomRight.$3);
    final glow = max(0.0, 1 - sqrt(pow(x - 0.2, 2) + pow(y - 0.15, 2)) / 0.55);
    r = min(255, r + (glow * 40).round());
    g = min(255, g + (glow * 40).round());
    b = min(255, b + (glow * 25).round());
    return (r, g, b, 255);
  }
}

img.Image _render(_Shape shape) {
  final out = img.Image(width: _size, height: _size, numChannels: 4);
  const n = _ss * _ss;
  for (var py = 0; py < _size; py++) {
    for (var px = 0; px < _size; px++) {
      var r = 0, g = 0, b = 0, a = 0;
      for (var sy = 0; sy < _ss; sy++) {
        for (var sx = 0; sx < _ss; sx++) {
          final x = (px + (sx + 0.5) / _ss) / _size;
          final y = (py + (sy + 0.5) / _ss) / _size;
          final c = shape.color(x, y);
          // สะสมแบบ premultiplied เพื่อขอบโปร่งใสไม่เป็นเงาดำ
          r += c.$1 * c.$4;
          g += c.$2 * c.$4;
          b += c.$3 * c.$4;
          a += c.$4;
        }
      }
      if (a == 0) {
        out.setPixelRgba(px, py, 0, 0, 0, 0);
      } else {
        out.setPixelRgba(px, py, r ~/ a, g ~/ a, b ~/ a, a ~/ n);
      }
    }
  }
  return out;
}

void _save(img.Image src, String path, int size) {
  final resized = img.copyResize(
    src,
    width: size,
    height: size,
    interpolation: img.Interpolation.average,
  );
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(img.encodePng(resized));
  stdout.writeln('wrote $path (${size}px)');
}

void main() {
  final rounded = _render(const _Shape(1.0, 0.22));
  final square = _render(const _Shape(1.0, 0));
  // maskable: ระบบตัดเป็นวงกลม/ทรงอื่น สัญลักษณ์ต้องอยู่ใน 80% กลางภาพ
  final maskable = _render(const _Shape(0.78, 0));

  _save(rounded, 'web/icons/Icon-192.png', 192);
  _save(rounded, 'web/icons/Icon-512.png', 512);
  _save(maskable, 'web/icons/Icon-maskable-192.png', 192);
  _save(maskable, 'web/icons/Icon-maskable-512.png', 512);
  _save(rounded, 'web/favicon.png', 64);
  _save(square, 'web/icons/og-image.png', 512);

  const android = {
    'mdpi': 48,
    'hdpi': 72,
    'xhdpi': 96,
    'xxhdpi': 144,
    'xxxhdpi': 192,
  };
  android.forEach((density, size) {
    _save(
      rounded,
      'android/app/src/main/res/mipmap-$density/ic_launcher.png',
      size,
    );
  });
}
