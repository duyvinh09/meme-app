import 'package:flutter/material.dart';

class GroupChatAvatar extends StatelessWidget {
  const GroupChatAvatar({super.key, required this.color, this.size = 54});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: .18),
        border: Border.all(color: color.withValues(alpha: .45), width: 1.5),
      ),
      child: Icon(Icons.groups_2_rounded, color: color, size: size * 26 / 54),
    );
  }
}
