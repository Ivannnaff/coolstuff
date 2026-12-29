import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';

import '../models/thrift_item.dart';
import '../theme/app_theme.dart';
import 'product_card.dart';

/// 2 columns on phones, 3 on large phones and small tablets, 4 on wide screens.
int masonryColumnsFor(double width) {
  if (width >= 1040) {
    return 4;
  }
  if (width >= 640) {
    return 3;
  }
  return 2;
}

SliverPadding productGridSliver({
  required List<ThriftItem> items,
  required bool Function(ThriftItem item) isWishlisted,
  required void Function(ThriftItem item) onTap,
  required bool Function(ThriftItem item) canWishlist,
  required void Function(ThriftItem item) onToggleWishlist,
  int crossAxisCount = 2,
  EdgeInsetsGeometry padding = EdgeInsets.zero,
}) {
  return SliverPadding(
    padding: padding,
    sliver: SliverMasonryGrid.count(
      crossAxisCount: crossAxisCount,
      mainAxisSpacing: 18,
      crossAxisSpacing: 12,
      childCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        return ProductCard(
          key: ValueKey('product-${item.id}'),
          item: item,
          isWishlisted: isWishlisted(item),
          onTap: () => onTap(item),
          onToggleWishlist: canWishlist(item) ? () => onToggleWishlist(item) : null,
        );
      },
    ),
  );
}

class ProductGridSkeleton extends StatelessWidget {
  const ProductGridSkeleton({
    super.key,
    required this.crossAxisCount,
    this.padding = EdgeInsets.zero,
  });

  final int crossAxisCount;
  final EdgeInsetsGeometry padding;

  static const List<double> _ratios = [1.0, 0.82, 1.15, 0.9, 1.0, 0.75];

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: padding,
      sliver: SliverMasonryGrid.count(
        crossAxisCount: crossAxisCount,
        mainAxisSpacing: 18,
        crossAxisSpacing: 12,
        childCount: crossAxisCount * 3,
        itemBuilder: (context, index) {
          final ratio = _ratios[index % _ratios.length];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AspectRatio(
                aspectRatio: ratio,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.fill,
                    borderRadius: BorderRadius.all(Radius.circular(18)),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              const _SkeletonBar(width: 92, height: 13),
              const SizedBox(height: 8),
              const _SkeletonBar(height: 11),
              const SizedBox(height: 6),
              _SkeletonBar(width: index.isEven ? 132 : 104, height: 11),
            ],
          );
        },
      ),
    );
  }
}

class _SkeletonBar extends StatelessWidget {
  const _SkeletonBar({this.width = double.infinity, required this.height});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AppColors.fill,
        borderRadius: BorderRadius.circular(6),
      ),
    );
  }
}
