import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_user.dart';
import '../models/thrift_item.dart';
import '../state/auth_provider.dart';
import '../state/chat_provider.dart';
import '../state/items_provider.dart';
import '../state/wishlist_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/badges.dart';
import '../widgets/brand_wordmark.dart';
import '../widgets/product_masonry.dart';
import '../widgets/status_views.dart';
import 'product_detail_screen.dart';
import 'product_form_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.onOpenExplore,
    required this.onOpenManage,
    required this.onOpenWishlist,
    required this.onOpenProfile,
  });

  final VoidCallback onOpenExplore;
  final VoidCallback onOpenManage;
  final VoidCallback onOpenWishlist;
  final VoidCallback onOpenProfile;

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    if (user == null) {
      return const SizedBox.shrink();
    }
    return SafeArea(
      bottom: false,
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth <= 0 || constraints.maxHeight <= 0) {
            return const SizedBox.shrink();
          }
          final itemsProvider = context.watch<ItemsProvider>();
          final wishlist = context.watch<WishlistProvider>();
          final columns = masonryColumnsFor(constraints.maxWidth);
          final isSeller = user.role.isSeller;

          void toggleWishlist(ThriftItem item) {
            final added = context.read<WishlistProvider>().toggle(item.id);
            showAppSnackBar(
              context,
              added ? 'Disimpan ke wishlist.' : 'Dihapus dari wishlist.',
            );
          }

          void openDetail(ThriftItem item) {
            Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => ProductDetailScreen(item: item)),
            );
          }

          void openCreateForm() {
            Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const ProductFormScreen()),
            );
          }

          final visibleItems = isSeller
              ? itemsProvider.itemsBySeller(user.id).take(8).toList()
              : itemsProvider.items.take(8).toList();
          final isLoading = itemsProvider.items.isEmpty &&
              (itemsProvider.isLoading || !itemsProvider.isLoaded) &&
              !itemsProvider.hasError;
          final error = itemsProvider.items.isEmpty ? itemsProvider.error : null;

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
                      child: _HomeHeader(
                        user: user,
                        wishlistCount: wishlist.count,
                        onOpenWishlist: onOpenWishlist,
                        onOpenProfile: isSeller ? onOpenProfile : null,
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
                        child: isSeller
                            ? _SellerIntro(user: user)
                            : _BuyerIntro(user: user),
                      ),
                    ),
                    if (isSeller)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                          child: _SellerOverview(
                            user: user,
                            onAddProduct: openCreateForm,
                          ),
                        ),
                      ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 26, 12, 12),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                isSeller ? 'Barang kamu' : 'Baru masuk',
                                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                      fontWeight: FontWeight.w800,
                                    ),
                              ),
                            ),
                            TextButton(
                              onPressed: isSeller ? onOpenManage : onOpenExplore,
                              child: Text(isSeller ? 'Kelola semua' : 'Lihat semua'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (isLoading)
                      ProductGridSkeleton(
                        crossAxisCount: columns,
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
                      )
                    else if (error != null)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: ErrorStatusView(
                          message: error,
                          onRetry: () => context.read<ItemsProvider>().reload(),
                        ),
                      )
                    else if (visibleItems.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: isSeller
                            ? StatusView(
                                icon: Icons.storefront_outlined,
                                title: 'Lapak kamu masih kosong',
                                message:
                                    'Tambah barang pertama supaya pembeli bisa menemukannya.',
                                actionLabel: 'Tambah barang',
                                actionIcon: Icons.add_rounded,
                                onAction: openCreateForm,
                              )
                            : StatusView(
                                icon: Icons.inventory_2_outlined,
                                title: 'Belum ada barang',
                                message: 'Barang yang baru dipasang penjual akan muncul di sini.',
                                actionLabel: 'Muat ulang',
                                actionIcon: Icons.refresh_rounded,
                                onAction: () => context.read<ItemsProvider>().reload(),
                              ),
                      )
                    else
                      productGridSliver(
                        items: visibleItems,
                        crossAxisCount: columns,
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
                        isWishlisted: (item) => wishlist.contains(item.id),
                        canWishlist: (item) => item.sellerId != user.id,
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
    );
  }
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({
    required this.user,
    required this.wishlistCount,
    required this.onOpenWishlist,
    this.onOpenProfile,
  });

  final AppUser user;
  final int wishlistCount;
  final VoidCallback onOpenWishlist;
  final VoidCallback? onOpenProfile;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 10, 0),
      child: Row(
        children: [
          const Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: BrandWordmark(fontSize: 30),
            ),
          ),
          IconButton(
            tooltip: 'Wishlist',
            onPressed: onOpenWishlist,
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(Icons.favorite_border_rounded, size: 24, color: AppColors.ink),
                if (wishlistCount > 0)
                  Positioned(
                    top: -7,
                    right: -11,
                    child: CountBadge(count: wishlistCount),
                  ),
              ],
            ),
          ),
          if (onOpenProfile != null)
            Tooltip(
              message: 'Buka profil',
              child: Semantics(
                button: true,
                label: 'Buka profil ${user.name}',
                child: InkWell(
                  onTap: onOpenProfile,
                  customBorder: const CircleBorder(),
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: Center(
                      child: Container(
                        width: 36,
                        height: 36,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                          color: AppColors.ink,
                          shape: BoxShape.circle,
                        ),
                        child: ExcludeSemantics(
                          child: Text(
                            user.initials,
                            style: const TextStyle(
                              fontFamily: 'PlusJakartaSans',
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            )
          else
            const SizedBox(width: 6),
        ],
      ),
    );
  }
}

class _BuyerIntro extends StatelessWidget {
  const _BuyerIntro({required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final firstName = user.name.trim().split(RegExp(r'\s+')).first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Halo, $firstName',
          style: const TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: AppColors.muted,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Barang preloved, dipilih satu per satu.',
          style: textTheme.displaySmall?.copyWith(fontSize: 30, height: 1.14),
        ),
      ],
    );
  }
}

class _SellerIntro extends StatelessWidget {
  const _SellerIntro({required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final firstName = user.name.trim().split(RegExp(r'\s+')).first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Halo, $firstName',
          style: const TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: AppColors.muted,
          ),
        ),
        const SizedBox(height: 6),
        Text('Lapak kamu.', style: textTheme.displaySmall?.copyWith(fontSize: 32, height: 1.1)),
        const SizedBox(height: 6),
        Text(
          'Pantau barang dan pesan pembeli dari satu tempat.',
          style: textTheme.bodySmall?.copyWith(fontSize: 13.5, height: 1.5),
        ),
      ],
    );
  }
}

class _SellerOverview extends StatelessWidget {
  const _SellerOverview({required this.user, required this.onAddProduct});

  final AppUser user;
  final VoidCallback onAddProduct;

  @override
  Widget build(BuildContext context) {
    final items = context.watch<ItemsProvider>().itemsBySeller(user.id);
    final unread = context.watch<ChatProvider>().totalUnread;
    final totalStock = items.fold<int>(0, (sum, item) => sum + item.stock);
    final loading = !context.watch<ItemsProvider>().isLoaded;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: _StatCard(
                value: loading ? '–' : '${items.length}',
                label: 'Barang aktif',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatCard(value: loading ? '–' : '$totalStock', label: 'Total stok'),
            ),
            const SizedBox(width: 10),
            Expanded(child: _StatCard(value: '$unread', label: 'Chat baru')),
          ],
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: onAddProduct,
          icon: const Icon(Icons.add_rounded, size: 20),
          label: const Text('Tambah barang'),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: const TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 22,
              height: 1.15,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.muted,
            ),
          ),
        ],
      ),
    );
  }
}
