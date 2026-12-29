import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/thrift_item.dart';
import '../state/auth_provider.dart';
import '../state/items_provider.dart';
import '../state/wishlist_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/product_masonry.dart';
import '../widgets/selectable_chip.dart';
import '../widgets/status_views.dart';
import 'product_detail_screen.dart';

enum _SortOption { newest, cheapest, priciest }

extension on _SortOption {
  String get label => switch (this) {
        _SortOption.newest => 'Terbaru',
        _SortOption.cheapest => 'Termurah',
        _SortOption.priciest => 'Termahal',
      };
}

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  final TextEditingController _searchController = TextEditingController();

  String _query = '';
  String _category = 'Semua';
  String? _condition;
  _SortOption _sort = _SortOption.newest;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool get _hasActiveFilter =>
      _query.trim().isNotEmpty || _category != 'Semua' || _condition != null;

  List<ThriftItem> _visibleItems(List<ThriftItem> source) {
    final query = _query.trim().toLowerCase();
    final filtered = source.where((item) {
      if (query.isNotEmpty && !item.title.toLowerCase().contains(query)) {
        return false;
      }
      if (_category != 'Semua' && item.category != _category) {
        return false;
      }
      if (_condition != null && item.condition != _condition) {
        return false;
      }
      return true;
    }).toList();

    switch (_sort) {
      case _SortOption.newest:
        filtered.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      case _SortOption.cheapest:
        filtered.sort((a, b) => a.price.compareTo(b.price));
      case _SortOption.priciest:
        filtered.sort((a, b) => b.price.compareTo(a.price));
    }
    return filtered;
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() => _query = '');
  }

  void _resetFilters() {
    _searchController.clear();
    setState(() {
      _query = '';
      _category = 'Semua';
      _condition = null;
      _sort = _SortOption.newest;
    });
  }

  Future<void> _openConditionSheet() async {
    const allLabel = 'Semua kondisi';
    final result = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) {
        final options = <(String, String?)>[
          (allLabel, null),
          for (final condition in kConditions) (condition, condition),
        ];
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Filter kondisi', style: Theme.of(sheetContext).textTheme.titleLarge),
                const SizedBox(height: 4),
                Text(
                  'Pilih satu kondisi barang.',
                  style: Theme.of(sheetContext).textTheme.bodySmall?.copyWith(fontSize: 13.5),
                ),
                const SizedBox(height: 10),
                for (final option in options)
                  _ConditionOptionTile(
                    label: option.$1,
                    selected: _condition == option.$2,
                    onTap: () => Navigator.of(sheetContext).pop(option.$2 ?? ''),
                  ),
              ],
            ),
          ),
        );
      },
    );
    if (result == null) {
      return;
    }
    setState(() => _condition = result.isEmpty ? null : result);
  }

  void _toggleWishlist(ThriftItem item) {
    final added = context.read<WishlistProvider>().toggle(item.id);
    showAppSnackBar(context, added ? 'Disimpan ke wishlist.' : 'Dihapus dari wishlist.');
  }

  void _openDetail(ThriftItem item) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ProductDetailScreen(item: item)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final itemsProvider = context.watch<ItemsProvider>();
    final wishlist = context.watch<WishlistProvider>();
    final user = context.watch<AuthProvider>().user;
    final categories = <String>['Semua', ...itemsProvider.categories];
    final visible = _visibleItems(itemsProvider.items);
    final isLoading = itemsProvider.items.isEmpty &&
        (itemsProvider.isLoading || !itemsProvider.isLoaded) &&
        !itemsProvider.hasError;
    final error = itemsProvider.items.isEmpty ? itemsProvider.error : null;

    return SafeArea(
      bottom: false,
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth <= 0 || constraints.maxHeight <= 0) {
            return const SizedBox.shrink();
          }
          final columns = masonryColumnsFor(constraints.maxWidth);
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
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Jelajah',
                                  style: textTheme.displaySmall?.copyWith(fontSize: 32),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Cari barang preloved dari semua kategori.',
                                  style: textTheme.bodySmall?.copyWith(fontSize: 13.5),
                                ),
                                const SizedBox(height: 18),
                                TextField(
                                  controller: _searchController,
                                  textInputAction: TextInputAction.search,
                                  onChanged: (value) => setState(() => _query = value),
                                  decoration: InputDecoration(
                                    hintText: 'Cari barang preloved',
                                    prefixIcon: const Icon(Icons.search_rounded, size: 22),
                                    suffixIcon: _query.isEmpty
                                        ? null
                                        : IconButton(
                                            tooltip: 'Hapus pencarian',
                                            onPressed: _clearSearch,
                                            icon: const Icon(Icons.close_rounded, size: 20),
                                          ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(
                            height: 56,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                              itemCount: categories.length,
                              separatorBuilder: (context, index) => const SizedBox(width: 8),
                              itemBuilder: (context, index) {
                                final category = categories[index];
                                return SelectableChip(
                                  label: category,
                                  selected: _category == category,
                                  onSelected: () => setState(() => _category = category),
                                );
                              },
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 8, 10, 10),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    isLoading ? 'Memuat barang...' : '${visible.length} barang',
                                    style: const TextStyle(
                                      fontFamily: 'PlusJakartaSans',
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.muted,
                                    ),
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed: isLoading ? null : _openConditionSheet,
                                  style: TextButton.styleFrom(
                                    foregroundColor: _condition != null
                                        ? AppColors.accentDeep
                                        : AppColors.ink,
                                    backgroundColor: _condition != null
                                        ? AppColors.accentSoft
                                        : Colors.transparent,
                                    padding: const EdgeInsets.symmetric(horizontal: 10),
                                  ),
                                  icon: Icon(
                                    _condition != null
                                        ? Icons.filter_alt_rounded
                                        : Icons.filter_alt_outlined,
                                    size: 18,
                                  ),
                                  label: Text(_condition ?? 'Kondisi'),
                                ),
                                PopupMenuButton<_SortOption>(
                                  tooltip: 'Urutkan barang',
                                  icon: const Icon(Icons.swap_vert_rounded),
                                  initialValue: _sort,
                                  onSelected: (value) => setState(() => _sort = value),
                                  itemBuilder: (menuContext) => [
                                    for (final option in _SortOption.values)
                                      PopupMenuItem<_SortOption>(
                                        value: option,
                                        child: Row(
                                          children: [
                                            SizedBox(
                                              width: 22,
                                              child: option == _sort
                                                  ? const Icon(
                                                      Icons.check_rounded,
                                                      size: 18,
                                                      color: AppColors.ink,
                                                    )
                                                  : null,
                                            ),
                                            Text(option.label),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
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
                    else if (itemsProvider.items.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: StatusView(
                          icon: Icons.inventory_2_outlined,
                          title: 'Belum ada barang',
                          message: 'Barang yang baru dipasang penjual akan muncul di sini.',
                          actionLabel: 'Muat ulang',
                          actionIcon: Icons.refresh_rounded,
                          onAction: () => context.read<ItemsProvider>().reload(),
                        ),
                      )
                    else if (visible.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: StatusView(
                          icon: Icons.search_off_rounded,
                          title: 'Belum ada yang cocok',
                          message: _hasActiveFilter
                              ? 'Coba kata kunci lain atau longgarkan filter yang dipakai.'
                              : 'Barang yang baru dipasang penjual akan muncul di sini.',
                          actionLabel: _hasActiveFilter ? 'Hapus filter' : 'Muat ulang',
                          actionIcon: _hasActiveFilter
                              ? Icons.restart_alt_rounded
                              : Icons.refresh_rounded,
                          onAction: _hasActiveFilter
                              ? _resetFilters
                              : () => context.read<ItemsProvider>().reload(),
                        ),
                      )
                    else
                      productGridSliver(
                        items: visible,
                        crossAxisCount: columns,
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
                        isWishlisted: (item) => wishlist.contains(item.id),
                        canWishlist: (item) => item.sellerId != user?.id,
                        onToggleWishlist: _toggleWishlist,
                        onTap: _openDetail,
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

class _ConditionOptionTile extends StatelessWidget {
  const _ConditionOptionTile({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      minLeadingWidth: 24,
      horizontalTitleGap: 10,
      onTap: onTap,
      leading: Icon(
        selected ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
        color: selected ? AppColors.accent : AppColors.lineStrong,
      ),
      title: Text(
        label,
        style: TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontSize: 14.5,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          color: AppColors.ink,
        ),
      ),
    );
  }
}
