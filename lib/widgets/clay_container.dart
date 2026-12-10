import 'package:flutter/material.dart';

class ClayContainer extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final Color color;
  final EdgeInsets padding;
  final bool pressed; // inset vs extruded look

  const ClayContainer({
    super.key,
    required this.child,
    this.borderRadius = 20,
    this.color = const Color(0xFFE0E5EC),
    this.padding = const EdgeInsets.all(16),
    this.pressed = false,
  });

  @override
  Widget build(BuildContext context) {
    final lightShadow = pressed
        ? BoxShadow(
            color: Colors.white.withValues(alpha: 0.7),
            offset: const Offset(-4, -4),
            blurRadius: 8,
            spreadRadius: -2,
          )
        : const BoxShadow(
            color: Colors.white,
            offset: Offset(-6, -6),
            blurRadius: 12,
          );
    final darkShadow = pressed
        ? BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            offset: const Offset(4, 4),
            blurRadius: 8,
            spreadRadius: -2,
          )
        : BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            offset: const Offset(6, 6),
            blurRadius: 12,
          );

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: [lightShadow, darkShadow],
      ),
      child: child,
    );
  }
}
