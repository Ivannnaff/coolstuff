import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Lowercase coolstuff wordmark. The closing period is always gold, like the
/// star accents on the burgundy corduroy.
class BrandWordmark extends StatelessWidget {
  const BrandWordmark({super.key, this.fontSize = 32, this.color, this.dotColor});

  final double fontSize;
  final Color? color;
  final Color? dotColor;

  @override
  Widget build(BuildContext context) {
    final baseColor = color ?? AppColors.ink;
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: 'coolstuff',
            style: TextStyle(
              fontFamily: 'Fraunces',
              fontSize: fontSize,
              height: 1.0,
              letterSpacing: -0.5,
              fontWeight: FontWeight.w600,
              color: baseColor,
            ),
          ),
          TextSpan(
            text: '.',
            style: TextStyle(
              fontFamily: 'Fraunces',
              fontSize: fontSize,
              height: 1.0,
              fontWeight: FontWeight.w600,
              color: dotColor ?? AppColors.gold,
            ),
          ),
        ],
      ),
      semanticsLabel: 'coolstuff',
    );
  }
}
