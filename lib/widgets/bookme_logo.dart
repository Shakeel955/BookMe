import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class BookMeLogo extends StatelessWidget {
  final double size;
  final Color backgroundColor;
  final Color iconColor;

  const BookMeLogo({
    super.key,
    this.size = 56,
    this.backgroundColor = Colors.white,
    this.iconColor = AppTheme.primary,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            decoration: BoxDecoration(
              color: backgroundColor,
              borderRadius: BorderRadius.circular(size * 0.28),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.secondary.withValues(alpha: 0.14),
                  blurRadius: size * 0.24,
                  offset: Offset(0, size * 0.08),
                ),
              ],
            ),
            child: Center(
              child: Icon(
                Icons.bed_rounded,
                size: size * 0.54,
                color: iconColor,
              ),
            ),
          ),
          Positioned(
            right: -size * 0.08,
            top: -size * 0.08,
            child: Container(
              width: size * 0.28,
              height: size * 0.28,
              decoration: BoxDecoration(
                color: AppTheme.lime,
                shape: BoxShape.circle,
                border: Border.all(color: backgroundColor, width: 2),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
