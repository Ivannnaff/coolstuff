import 'package:flutter/material.dart';

import '../models/thrift_item.dart';
import '../theme/app_theme.dart';
import 'product_image.dart';

/// Pinterest-style item card: photo on top, price and title underneath.
class ProductCard extends StatelessWidget {
  const ProductCard({
    super.key,
    required this.item,
    required this.onTap,
    this.isWishlisted = false,
    this.onToggleWishlist,
  });

  final ThriftItem item;
  final VoidCallback onTap;
  final bool isWishlisted;

  /// Null hides the heart, for example on the seller's own items.
  final VoidCallback? onToggleWishlist;

  @override
  Widget build(BuildContext context) {
    final discount = item.discountPercent;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                AspectRatio(
                  aspectRatio: item.safeAspectRatio,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: ProductImage(imageUrl: item.imageUrl),
                  ),
                ),
                if (!item.inStock)
                  const Positioned(left: 8, bottom: 8, child: _StockBadge()),
                if (onToggleWishlist != null)
                  Positioned(
                    top: 2,
                    right: 2,
                    child: WishlistHeartButton(
                      isWishlisted: isWishlisted,
                      onTap: onToggleWishlist!,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Flexible(
                  child: Text(
                    item.formattedPrice,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: 14.5,
                      height: 1.2,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                ),
                if (discount > 0) ...[
                  const SizedBox(width: 6),
                  DiscountPill(percent: discount),
                ],
              ],
            ),
            const SizedBox(height: 3),
            Text(
              item.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 13,
                height: 1.32,
                fontWeight: FontWeight.w500,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              item.conditionAndSize,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 11.5,
                height: 1.3,
                fontWeight: FontWeight.w500,
                color: AppColors.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DiscountPill extends StatelessWidget {
  const DiscountPill({super.key, required this.percent});

  final int percent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.accentSoft,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        '-$percent%',
        style: const TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontSize: 10.5,
          height: 1.15,
          fontWeight: FontWeight.w800,
          color: AppColors.accentDeep,
        ),
      ),
    );
  }
}

class WishlistHeartButton extends StatelessWidget {
  const WishlistHeartButton({
    super.key,
    required this.isWishlisted,
    required this.onTap,
  });

  final bool isWishlisted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: isWishlisted ? 'Hapus dari wishlist' : 'Simpan ke wishlist',
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.94),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.12),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Icon(
                  isWishlisted ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                  size: 18,
                  color: isWishlisted ? AppColors.accent : AppColors.ink,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StockBadge extends StatelessWidget {
  const _StockBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Text(
        'Stok habis',
        style: TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontSize: 10.5,
          height: 1.15,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
  }
}
