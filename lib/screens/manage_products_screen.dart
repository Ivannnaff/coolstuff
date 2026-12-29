import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/api_exception.dart';
import '../models/thrift_item.dart';
import '../state/auth_provider.dart';
import '../state/items_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/product_image.dart';
import '../widgets/status_views.dart';
import 'product_detail_screen.dart';
import 'product_form_screen.dart';

class ManageProductsScreen extends StatefulWidget {
  const ManageProductsScreen({super.key});

  @override
  State<ManageProductsScreen> createState() => _ManageProductsScreenState();
}

class _ManageProductsScreenState extends State<ManageProductsScreen> {
  void _openCreate() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const ProductFormScreen()),
    );
  }

  void _openEdit(ThriftItem item) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ProductFormScreen(item: item)),
    );
  }

  void _openDetail(ThriftItem item) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ProductDetailScreen(item: item)),
    );
  }

  Future<void> _deleteProduct(ThriftItem item) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Hapus barang?',
      message:
          '"${item.title}" akan dihapus dari lapak. Semua percakapan dan pesan tentang barang ini juga ikut terhapus.',
      confirmLabel: 'Hapus',
      destructive: true,
    );
    if (!confirmed || !mounted) {
      return;
    }
    try {
      await context.read<ItemsProvider>().deleteProduct(item.id);
      if (mounted) {
        showAppSnackBar(context, 'Barang dihapus.');
      }
    } on ApiException catch (error) {
      if (mounted) {
        showAppSnackBar(context, error.message, isError: true);
      }
    } catch (_) {
      if (mounted) {
        showAppSnackBar(context, 'Tidak bisa menghapus barang. Periksa koneksi lalu coba lagi.', isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final user = context.watch<AuthProvider>().user;
    if (user == null) {
      return const SizedBox.shrink();
    }
    final itemsProvider = context.watch<ItemsProvider>();
    final items = itemsProvider.itemsBySeller(user.id);
    final totalStock = items.fold<int>(0, (sum, item) => sum + item.stock);
    final isLoading = items.isEmpty &&
        (itemsProvider.isLoading || !itemsProvider.isLoaded) &&
        !itemsProvider.hasError;
    final error = items.isEmpty ? itemsProvider.error : null;

    return SafeArea(
      bottom: false,
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth <= 0 || constraints.maxHeight <= 0) {
            return const SizedBox.shrink();
          }
          return RefreshIndicator(
            color: AppColors.accent,
            onRefresh: () => context.read<ItemsProvider>().refresh(),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Kelola barang',
                              style: textTheme.displaySmall?.copyWith(fontSize: 32),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Atur harga, stok, dan detail barang yang kamu pasang di lapak.',
                              style: textTheme.bodySmall?.copyWith(fontSize: 13.5),
                            ),
                            const SizedBox(height: 16),
                            FilledButton.icon(
                              onPressed: _openCreate,
                              icon: const Icon(Icons.add_rounded, size: 20),
                              label: const Text('Tambah barang'),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              '${items.length} barang · Total stok $totalStock',
                              style: const TextStyle(
                                fontFamily: 'PlusJakartaSans',
                                fontSize: 12.5,
                                height: 1.3,
                                fontWeight: FontWeight.w600,
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (isLoading)
                      const SliverFillRemaining(
                        hasScrollBody: false,
                        child: Padding(
                          padding: EdgeInsets.only(bottom: 80),
                          child: Center(
                            child: SizedBox(
                              width: 26,
                              height: 26,
                              child: CircularProgressIndicator(strokeWidth: 2.4),
                            ),
                          ),
                        ),
                      )
                    else if (error != null)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: ErrorStatusView(
                          message: error,
                          onRetry: () => context.read<ItemsProvider>().reload(),
                        ),
                      )
                    else if (items.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: StatusView(
                          icon: Icons.storefront_outlined,
                          title: 'Lapak kamu masih kosong',
                          message: 'Tambah barang pertama supaya pembeli bisa menemukannya.',
                          actionLabel: 'Tambah barang',
                          actionIcon: Icons.add_rounded,
                          onAction: _openCreate,
                        ),
                      )
                    else
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
                        sliver: SliverList.builder(
                          itemCount: items.length,
                          itemBuilder: (context, index) {
                            final item = items[index];
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _ManagedProductTile(
                                key: ValueKey('managed-${item.id}'),
                                item: item,
                                onTap: () => _openDetail(item),
                                onEdit: () => _openEdit(item),
                                onDelete: () => _deleteProduct(item),
                              ),
                            );
                          },
                        ),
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

class _ManagedProductTile extends StatelessWidget {
  const _ManagedProductTile({
    super.key,
    required this.item,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });

  final ThriftItem item;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final outOfStock = !item.inStock;
    return Material(
      color: AppColors.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.line),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 84,
                  height: 84,
                  child: ProductImage(imageUrl: item.imageUrl),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 14,
                        height: 1.3,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item.formattedPrice,
                      style: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 15,
                        height: 1.25,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Stok ${item.stock} · ${item.condition} · ${item.sizeLabel}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 12,
                        height: 1.3,
                        fontWeight: FontWeight.w500,
                        color: outOfStock ? AppColors.danger : AppColors.muted,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _TileAction(
                          label: 'Ubah',
                          icon: Icons.edit_outlined,
                          background: AppColors.ink,
                          foreground: Colors.white,
                          onTap: onEdit,
                        ),
                        _TileAction(
                          label: 'Hapus',
                          icon: Icons.delete_outline_rounded,
                          background: AppColors.dangerSoft,
                          foreground: AppColors.danger,
                          onTap: onDelete,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TileAction extends StatelessWidget {
  const _TileAction({
    required this.label,
    required this.icon,
    required this.background,
    required this.foreground,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color background;
  final Color foreground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      onTap: onTap,
      child: ExcludeSemantics(
        child: Material(
          color: background,
          borderRadius: BorderRadius.circular(12),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 16, color: foreground),
                    const SizedBox(width: 6),
                    Text(
                      label,
                      style: TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 12.5,
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                        color: foreground,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
