import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

class ShimmerEmailTile extends StatelessWidget {
  const ShimmerEmailTile({super.key});

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: const Color(0xFFE5E7EB),
      highlightColor: Colors.white,
      child: Card(
        margin: const EdgeInsets.only(bottom: 10),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              const CircleAvatar(radius: 22, backgroundColor: Colors.white),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(height: 14, width: 160, color: Colors.white),
                    const SizedBox(height: 10),
                    Container(height: 12, color: Colors.white),
                    const SizedBox(height: 8),
                    Container(height: 12, width: 220, color: Colors.white),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
