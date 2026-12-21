import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

class ImageService {
  static const int maxBytes = 200 * 1024;
  static final ImagePicker _picker = ImagePicker();

  static Future<String?> pickAndCompress(
    ImageSource source, {
    int maxDimension = 1024,
  }) async {
    final file = await _picker.pickImage(
      source: source,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 90,
    );
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    final result = await compute(
      _compress,
      _CompressArgs(bytes, maxDimension, maxBytes),
    );
    return base64Encode(result);
  }

  static Future<String?> pickWithChooser(
    BuildContext context, {
    int maxDimension = 1024,
  }) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_camera_rounded),
                title: const Text('ถ่ายรูป'),
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_rounded),
                title: const Text('เลือกจากคลังภาพ'),
                onTap: () => Navigator.pop(ctx, ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );
    if (source == null) return null;
    return pickAndCompress(source, maxDimension: maxDimension);
  }

  static Uint8List _compress(_CompressArgs args) {
    final decoded = img.decodeImage(args.bytes);
    if (decoded == null) {
      throw Exception('ไม่สามารถอ่านไฟล์รูปภาพได้');
    }
    var image = img.bakeOrientation(decoded);
    var dimension = args.maxDimension;
    while (true) {
      final longest = image.width > image.height ? image.width : image.height;
      final resized = longest > dimension
          ? (image.width >= image.height
                ? img.copyResize(image, width: dimension)
                : img.copyResize(image, height: dimension))
          : image;
      for (var quality = 85; quality >= 35; quality -= 10) {
        final out = img.encodeJpg(resized, quality: quality);
        if (out.lengthInBytes <= args.limit) {
          return out;
        }
      }
      if (dimension <= 240) {
        return img.encodeJpg(resized, quality: 30);
      }
      dimension = (dimension * 0.75).round();
      image = resized;
    }
  }
}

class _CompressArgs {
  final Uint8List bytes;
  final int maxDimension;
  final int limit;
  const _CompressArgs(this.bytes, this.maxDimension, this.limit);
}
