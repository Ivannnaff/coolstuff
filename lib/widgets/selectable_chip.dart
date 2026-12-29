import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Filter chip with the active state rendered in solid ink.
class SelectableChip extends StatelessWidget {
  const SelectableChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
    this.dense = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: onSelected,
      child: ExcludeSemantics(
        child: Material(
          color: selected ? AppColors.ink : AppColors.surface,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: selected ? AppColors.ink : AppColors.line),
          ),
          child: InkWell(
            onTap: onSelected,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: dense ? 38 : 44),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: dense ? 12 : 14, vertical: dense ? 8 : 10),
                child: Center(
                  widthFactor: 1,
                  child: Text(
                    label,
                    style: TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: dense ? 12.5 : 13,
                      height: 1.15,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                      color: selected ? Colors.white : AppColors.ink,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
