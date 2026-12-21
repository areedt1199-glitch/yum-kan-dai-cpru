import 'package:flutter/material.dart';

import '../models/borrow_request.dart';

class StatusChip extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;

  const StatusChip({
    super.key,
    required this.label,
    required this.color,
    this.icon,
  });

  factory StatusChip.request(String status) => StatusChip(
    label: RequestStatus.label(status),
    color: RequestStatus.color(status),
    icon: RequestStatus.icon(status),
  );

  factory StatusChip.item(String status) => status == 'available'
      ? const StatusChip(
          label: 'ว่างให้ยืม',
          color: Color(0xFF0E9F6E),
          icon: Icons.check_circle_rounded,
        )
      : const StatusChip(
          label: 'ถูกยืมอยู่',
          color: Color(0xFF8B5CF6),
          icon: Icons.schedule_rounded,
        );

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
