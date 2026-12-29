import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/thrift_item.dart';
import '../state/auth_provider.dart';
import '../state/items_provider.dart';
import '../state/wishlist_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/product_masonry.dart';
import '../widgets/status_views.dart';
import 'product_detail_screen.dart';

class WishlistScreen extends StatelessWidget {
  const WishlistScreen({super.key, this.onExplore});

  /// Called after this screen is popped when the user wants to browse items.
  final VoidCallback? onExplore;

  @override
  Widget build(BuildContext context) {
    final itemsProvider = context.watch<ItemsProvider>();
    final wishlist = context.watch<WishlistProvider>();
    final userId = context.watch<AuthProvider>().user?.id;
    final items = itemsProvider.items
        .where((item) => wishlist.contains(item.id) && item.sellerId != userId)
        .toList();

    void toggleWishlist(ThriftItem item) {
      final added = context.read<WishlistProvider>().toggle(item.id);
      showAppSnackBar(context, added ? 'Disimpan ke wishlist.' : 'Dihapus dari wishlist.');
    }

    void openDetail(ThriftItem item) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => ProductDetailScreen(item: item)),
      );
    }

    void goExplore() {
      Navigator.of(context).pop();
      onExplore?.call();
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Wishlist')),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth <= 0 || constraints.maxHeight <= 0) {
              return const SizedBox.shrink();
            }
            final columns = masonryColumnsFor(constraints.maxWidth);
            if (items.isEmpty) {
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1100),
                  child: CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: StatusView(
                          icon: Icons.favorite_border_rounded,
                          title: 'Wishlist masih kosong',
                          message:
                              'Ketuk ikon hati di barang yang kamu suka supaya mudah dicari lagi.',
                          actionLabel: onExplore == null ? null : 'Cari barang',
                          actionIcon: Icons.explore_outlined,
                          onAction: onExplore == null ? null : goExplore,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }
            return RefreshIndicator(
              color: AppColors.accent,
              onRefresh: () => context.read<ItemsProvider>().refresh(),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1100),
                  child: CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 2, 20, 14),
                          child: Text(
                            '${items.length} barang disimpan',
                            style: const TextStyle(
                              fontFamily: 'PlusJakartaSans',
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                              color: AppColors.muted,
                            ),
                          ),
                        ),
                      ),
                      productGridSliver(
                        items: items,
                        crossAxisCount: columns,
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
                        isWishlisted: (item) => true,
                        canWishlist: (item) => item.sellerId != userId,
                        onToggleWishlist: toggleWishlist,
                        onTap: openDetail,
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
