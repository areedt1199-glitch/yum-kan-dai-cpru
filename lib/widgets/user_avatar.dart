import 'package:flutter/material.dart';

import '../theme.dart';
import 'base64_image.dart';

class UserAvatar extends StatelessWidget {
  final String photo;
  final String name;
  final double radius;

  const UserAvatar({
    super.key,
    required this.photo,
    required this.name,
    this.radius = 22,
  });

  @override
  Widget build(BuildContext context) {
    ImageProvider? provider;
    if (photo.startsWith('http')) {
      provider = NetworkImage(photo);
    } else if (photo.isNotEmpty) {
      final bytes = decodeBase64Cached(photo);
      if (bytes != null) provider = MemoryImage(bytes);
    }
    final initial = name.trim().isEmpty ? '?' : name.trim().characters.first;
    return CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.primary.withValues(alpha: 0.15),
      foregroundImage: provider,
      child: Text(
        initial.toUpperCase(),
        style: TextStyle(
          fontSize: radius * 0.8,
          fontWeight: FontWeight.w600,
          color: AppColors.primaryDark,
        ),
      ),
    );
  }
}
