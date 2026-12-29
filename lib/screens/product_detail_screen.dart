import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/api_exception.dart';
import '../models/app_user.dart';
import '../models/thrift_item.dart';
import '../state/auth_provider.dart';
import '../state/chat_provider.dart';
import '../state/items_provider.dart';
import '../state/wishlist_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/badges.dart';
import '../widgets/product_card.dart';
import '../widgets/product_image.dart';
import 'chat_room_screen.dart';
import 'product_form_screen.dart';

class ProductDetailScreen extends StatefulWidget {
  const ProductDetailScreen({super.key, required this.item});

  final ThriftItem item;

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  bool _startingChat = false;

  Future<void> _startChat(ThriftItem item) async {
    if (_startingChat) {
      return;
    }
    setState(() => _startingChat = true);
    final chat = context.read<ChatProvider>();
    final navigator = Navigator.of(context);
    try {
      final conversation = await chat.startConversation(item.id);
      if (!mounted) {
        return;
      }
      await navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => ChatRoomScreen(conversationId: conversation.id),
        ),
      );
    } on ApiException catch (error) {
      if (mounted) {
        showAppSnackBar(context, error.message, isError: true);
      }
    } catch (_) {
      if (mounted) {
        showAppSnackBar(
          context,
          'Tidak bisa memulai chat. Periksa koneksi lalu coba lagi.',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _startingChat = false);
      }
    }
  }

  void _openEdit(ThriftItem item) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ProductFormScreen(item: item)),
    );
  }

  void _toggleWishlist(ThriftItem item) {
    final added = context.read<WishlistProvider>().toggle(item.id);
    showAppSnackBar(context, added ? 'Disimpan ke wishlist.' : 'Dihapus dari wishlist.');
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final itemsProvider = context.watch<ItemsProvider>();
    final live = itemsProvider.findById(widget.item.id) ?? widget.item;
    final wishlist = context.watch<WishlistProvider>();
    final chat = context.watch<ChatProvider>();

    final isOwner = user != null && live.sellerId == user.id;
    final isBuyer = user?.role == UserRole.buyer;
    final canWishlist = isBuyer && !isOwner;
    final isWishlisted = wishlist.contains(live.id);
    final sellerOnline = !isOwner && chat.isOnline(live.sellerId);
    final discount = live.discountPercent;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail barang'),
        actions: [
          if (canWishlist)
            IconButton(
              tooltip: isWishlisted ? 'Hapus dari wishlist' : 'Simpan ke wishlist',
              onPressed: () => _toggleWishlist(live),
              icon: Icon(
                isWishlisted ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                color: isWishlisted ? AppColors.accent : AppColors.ink,
              ),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth <= 0 || constraints.maxHeight <= 0) {
              return const SizedBox.shrink();
            }
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: AspectRatio(
                          aspectRatio: live.safeAspectRatio,
                          child: ProductImage(
                            imageUrl: live.imageUrl,
                            semanticLabel: 'Foto ${live.title}',
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _MetaPill(label: live.condition, dark: true),
                          _MetaPill(label: live.category),
                          _MetaPill(label: live.sizeLabel),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 10,
                        runSpacing: 4,
                        children: [
                          Text(
                            live.formattedPrice,
                            style: const TextStyle(
                              fontFamily: 'PlusJakartaSans',
                              fontSize: 27,
                              height: 1.15,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                              color: AppColors.ink,
                            ),
                          ),
                          if (live.discountPercent > 0)
                            Text(
                              live.formattedOriginalPrice,
                              style: const TextStyle(
                                fontFamily: 'PlusJakartaSans',
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: AppColors.muted,
                                decoration: TextDecoration.lineThrough,
                                decorationColor: AppColors.muted,
                              ),
                            ),
                          if (discount > 0) DiscountPill(percent: discount),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        live.title,
                        style: const TextStyle(
                          fontFamily: 'PlusJakartaSans',
                          fontSize: 22,
                          height: 1.28,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Icon(
                            live.inStock
                                ? Icons.inventory_2_outlined
                                : Icons.remove_shopping_cart_outlined,
                            size: 16,
                            color: live.inStock ? AppColors.muted : AppColors.danger,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            live.inStock
                                ? (live.stock == 1
                                    ? 'Tersisa 1 barang'
                                    : 'Tersedia ${live.stock} barang')
                                : 'Stok habis',
                            style: TextStyle(
                              fontFamily: 'PlusJakartaSans',
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: live.inStock ? AppColors.muted : AppColors.danger,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      _SellerCard(
                        item: live,
                        isOwner: isOwner,
                        isOnline: sellerOnline,
                      ),
                      const SizedBox(height: 24),
                      const Text(
                        'Deskripsi',
                        style: TextStyle(
                          fontFamily: 'PlusJakartaSans',
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        live.description,
                        style: const TextStyle(
                          fontFamily: 'PlusJakartaSans',
                          fontSize: 15,
                          height: 1.6,
                          color: Color(0xFF3F3B37),
                        ),
                      ),
                      if (isBuyer) ...[
                        const SizedBox(height: 24),
                        const _HowToBuyCard(),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
      bottomNavigationBar: _buildBottomBar(
        live: live,
        isOwner: isOwner,
        isBuyer: isBuyer,
      ),
    );
  }

  Widget _buildBottomBar({
    required ThriftItem live,
    required bool isOwner,
    required bool isBuyer,
  }) {
    Widget? action;
    if (isOwner) {
      action = FilledButton.icon(
        onPressed: () => _openEdit(live),
        icon: const Icon(Icons.edit_outlined, size: 19),
        label: const Text('Ubah barang'),
      );
    } else if (isBuyer) {
      final canChat = live.inStock && !_startingChat;
      action = FilledButton.icon(
        onPressed: canChat ? () => _startChat(live) : null,
        icon: _startingChat
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2.2, color: AppColors.ink),
              )
            : Icon(
                live.inStock
                    ? Icons.chat_bubble_outline_rounded
                    : Icons.remove_shopping_cart_outlined,
                size: 19,
              ),
        label: Text(live.inStock ? 'Chat penjual' : 'Stok habis'),
      );
    }
    if (action == null) {
      return const SizedBox.shrink();
    }
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.background,
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(20, 10, 20, 12),
        // heightFactor keeps the bar as tall as its button; a plain Center
        // would expand to the full screen height offered by Scaffold.
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: SizedBox(width: double.infinity, child: action),
          ),
        ),
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({required this.label, this.dark = false});

  final String label;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: dark ? AppColors.ink : AppColors.surface,
        borderRadius: BorderRadius.circular(8),
        border: dark ? null : Border.all(color: AppColors.line),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontSize: 12,
          height: 1.2,
          fontWeight: FontWeight.w700,
          color: dark ? Colors.white : AppColors.ink,
        ),
      ),
    );
  }
}

class _SellerCard extends StatelessWidget {
  const _SellerCard({required this.item, required this.isOwner, required this.isOnline});

  final ThriftItem item;
  final bool isOwner;
  final bool isOnline;

  String get _initials {
    final parts = item.sellerName.trim().split(RegExp(r'\s+')).where((part) => part.isNotEmpty).toList();
    if (parts.isEmpty) {
      return '?';
    }
    final first = parts.first.substring(0, 1);
    final second = parts.length > 1 ? parts[1].substring(0, 1) : '';
    return (first + second).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: const BoxDecoration(color: AppColors.ink, shape: BoxShape.circle),
            child: Text(
              _initials,
              style: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.sellerName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 3),
                if (isOwner)
                  const Text(
                    'Barang milik kamu',
                    style: TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.muted,
                    ),
                  )
                else
                  Row(
                    children: [
                      if (isOnline) ...[
                        const OnlineDot(),
                        const SizedBox(width: 6),
                        const Text(
                          'Online',
                          style: TextStyle(
                            fontFamily: 'PlusJakartaSans',
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.ink,
                          ),
                        ),
                      ] else
                        const Text(
                          'Sedang offline',
                          style: TextStyle(
                            fontFamily: 'PlusJakartaSans',
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: AppColors.muted,
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.fill,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text(
              'Penjual',
              style: TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HowToBuyCard extends StatelessWidget {
  const _HowToBuyCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: AppColors.fill,
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Cara beli',
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          SizedBox(height: 4),
          Text(
            'Transaksi diatur langsung dengan penjual lewat chat.',
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 12.5,
              height: 1.45,
              color: AppColors.muted,
            ),
          ),
          SizedBox(height: 12),
          _BuyStep(number: '1', text: 'Tanyakan stok dan tawar harga lewat chat.'),
          SizedBox(height: 9),
          _BuyStep(number: '2', text: 'Sepakati pengiriman dan pembayaran dengan penjual.'),
        ],
      ),
    );
  }
}

class _BuyStep extends StatelessWidget {
  const _BuyStep({required this.number, required this.text});

  final String number;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 22,
          height: 22,
          alignment: Alignment.center,
          decoration: const BoxDecoration(color: AppColors.surface, shape: BoxShape.circle),
          child: Text(
            number,
            style: const TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Text(
              text,
              style: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 13,
                height: 1.45,
                fontWeight: FontWeight.w500,
                color: AppColors.ink,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
