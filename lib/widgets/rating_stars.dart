import 'package:flutter/material.dart';

import '../theme.dart';

class RatingStars extends StatelessWidget {
  final double rating;
  final double size;

  const RatingStars({super.key, required this.rating, this.size = 16});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (i) {
        final value = rating - i;
        final icon = value >= 1
            ? Icons.star_rounded
            : value >= 0.5
            ? Icons.star_half_rounded
            : Icons.star_outline_rounded;
        return Icon(icon, size: size, color: AppColors.accent);
      }),
    );
  }
}

class RatingInput extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChanged;

  const RatingInput({super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(5, (i) {
        final selected = i < value;
        return IconButton(
          iconSize: 38,
          onPressed: () => onChanged(i + 1),
          icon: Icon(
            selected ? Icons.star_rounded : Icons.star_outline_rounded,
            color: AppColors.accent,
          ),
        );
      }),
    );
  }
}
