import 'package:flutter/material.dart';

import '../../../../core/constants.dart';

class CategoryChip extends StatelessWidget {
  const CategoryChip({required this.category, super.key});

  final CategoryType category;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: category.color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(category.icon, color: category.color, size: 14),
          const SizedBox(width: 6),
          Text(
            category.shortLabel,
            style: TextStyle(
              color: category.color,
              fontWeight: FontWeight.w800,
              fontSize: 12,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}
