import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class CountBadge extends StatelessWidget {
  const CountBadge({super.key, required this.count, this.outlined = false});

  final int count;

  /// White ring used when the badge sits on a dark surface.
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$count belum dibaca',
      child: ExcludeSemantics(
        child: Container(
          constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.accent,
            borderRadius: BorderRadius.circular(10),
            border: outlined ? Border.all(color: Colors.white, width: 1.5) : null,
          ),
          child: Text(
            formatCountBadge(count),
            style: const TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 10,
              height: 1.15,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}

class OnlineDot extends StatelessWidget {
  const OnlineDot({super.key, this.size = 8});

  final double size;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(color: AppColors.online, shape: BoxShape.circle),
      ),
    );
  }
}
