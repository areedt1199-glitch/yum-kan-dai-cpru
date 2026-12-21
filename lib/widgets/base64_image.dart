import 'dart:collection';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import '../theme.dart';

class _ImageCache {
  static final LinkedHashMap<int, Uint8List> _cache = LinkedHashMap();
  static const int _maxEntries = 80;

  static Uint8List? get(String data) {
    if (data.isEmpty) return null;
    final key = Object.hash(data.length, data.hashCode);
    final hit = _cache.remove(key);
    if (hit != null) {
      _cache[key] = hit;
      return hit;
    }
    try {
      final bytes = base64Decode(data);
      _cache[key] = bytes;
      if (_cache.length > _maxEntries) {
        _cache.remove(_cache.keys.first);
      }
      return bytes;
    } catch (_) {
      return null;
    }
  }
}

Uint8List? decodeBase64Cached(String data) => _ImageCache.get(data);

class Base64Image extends StatelessWidget {
  final String data;
  final BoxFit fit;
  final double? width;
  final double? height;
  final BorderRadius borderRadius;
  final IconData placeholderIcon;

  const Base64Image({
    super.key,
    required this.data,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.borderRadius = BorderRadius.zero,
    this.placeholderIcon = Icons.inventory_2_rounded,
  });

  @override
  Widget build(BuildContext context) {
    final bytes = decodeBase64Cached(data);
    final child = bytes == null
        ? Container(
            width: width,
            height: height,
            color: AppColors.surface,
            alignment: Alignment.center,
            child: Icon(
              placeholderIcon,
              color: AppColors.blue.withValues(alpha: 0.7),
              size: 40,
            ),
          )
        : Image.memory(
            bytes,
            width: width,
            height: height,
            fit: fit,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => Container(
              width: width,
              height: height,
              color: AppColors.surface,
              child: const Icon(Icons.broken_image_rounded),
            ),
          );
    return ClipRRect(borderRadius: borderRadius, child: child);
  }
}

class FullScreenImage extends StatelessWidget {
  final String data;
  final String title;
  const FullScreenImage({super.key, required this.data, required this.title});

  static void open(BuildContext context, String data, String title) {
    if (data.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FullScreenImage(data: data, title: title),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(title, style: const TextStyle(color: Colors.white)),
      ),
      body: Center(
        child: InteractiveViewer(
          maxScale: 5,
          child: Base64Image(data: data, fit: BoxFit.contain),
        ),
      ),
    );
  }
}
