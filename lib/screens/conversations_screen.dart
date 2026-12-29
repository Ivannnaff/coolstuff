import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/api_exception.dart';
import '../models/conversation.dart';
import '../state/auth_provider.dart';
import '../state/chat_provider.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/badges.dart';
import '../widgets/product_image.dart';
import '../widgets/status_views.dart';
import 'chat_room_screen.dart';

class ConversationsScreen extends StatefulWidget {
  const ConversationsScreen({super.key});

  @override
  State<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends State<ConversationsScreen> {
  Future<void> _deleteConversation(Conversation conversation, String? userId) async {
    final counterpart = userId == null ? 'pengguna lain' : conversation.counterpartFor(userId).name;
    final confirmed = await showConfirmDialog(
      context,
      title: 'Hapus percakapan?',
      message: 'Semua pesan dengan $counterpart tentang barang ini akan dihapus.',
      confirmLabel: 'Hapus',
      destructive: true,
    );
    if (!confirmed || !mounted) {
      return;
    }
    final chat = context.read<ChatProvider>();
    try {
      await chat.deleteConversation(conversation.id);
      if (mounted) {
        showAppSnackBar(context, 'Percakapan dihapus.');
      }
    } on ApiException catch (error) {
      if (mounted) {
        showAppSnackBar(context, error.message, isError: true);
      }
    } catch (_) {
      if (mounted) {
        showAppSnackBar(context, 'Tidak bisa menghapus percakapan. Periksa koneksi lalu coba lagi.', isError: true);
      }
    }
  }

  void _openRoom(Conversation conversation) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChatRoomScreen(conversationId: conversation.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final user = context.watch<AuthProvider>().user;
    final chat = context.watch<ChatProvider>();
    final userId = user?.id;
    final isSeller = user?.role.isSeller ?? false;
    final conversations = chat.conversations;
    final initialLoading = chat.initialLoading;
    final error = conversations.isEmpty ? chat.conversationsError : null;

    return SafeArea(
      bottom: false,
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth <= 0 || constraints.maxHeight <= 0) {
            return const SizedBox.shrink();
          }
          return RefreshIndicator(
            color: AppColors.accent,
            onRefresh: () => context.read<ChatProvider>().refreshConversations(),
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
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Chat',
                              style: textTheme.displaySmall?.copyWith(fontSize: 32),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              isSeller
                                  ? 'Pesan pembeli soal barang kamu.'
                                  : 'Tanya stok dan tawar harga langsung ke penjual.',
                              style: textTheme.bodySmall?.copyWith(fontSize: 13.5),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (initialLoading)
                      const SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                          child: SizedBox(
                            width: 26,
                            height: 26,
                            child: CircularProgressIndicator(strokeWidth: 2.4),
                          ),
                        ),
                      )
                    else if (error != null)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: ErrorStatusView(
                          message: error,
                          onRetry: () => context.read<ChatProvider>().retryConversations(),
                        ),
                      )
                    else if (conversations.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: StatusView(
                          icon: Icons.chat_bubble_outline_rounded,
                          title: 'Belum ada percakapan',
                          message: isSeller
                              ? 'Pembeli yang tertarik pada barangmu akan muncul di sini.'
                              : 'Buka detail barang lalu ketuk Chat penjual untuk mulai bertanya.',
                        ),
                      )
                    else
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
                        sliver: SliverList.builder(
                          itemCount: conversations.length,
                          itemBuilder: (context, index) {
                            final conversation = conversations[index];
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _ConversationTile(
                                key: ValueKey('conversation-${conversation.id}'),
                                conversation: conversation,
                                currentUserId: userId,
                                isOnline: userId != null &&
                                    chat.isOnline(conversation.counterpartFor(userId).id),
                                isTyping: chat.typingUserIds(conversation.id).isNotEmpty,
                                onTap: () => _openRoom(conversation),
                                onDelete: () => _deleteConversation(conversation, userId),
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

class _ConversationTile extends StatelessWidget {
  const _ConversationTile({
    super.key,
    required this.conversation,
    required this.currentUserId,
    required this.isOnline,
    required this.isTyping,
    required this.onTap,
    required this.onDelete,
  });

  final Conversation conversation;
  final String? currentUserId;
  final bool isOnline;
  final bool isTyping;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final counterpart = currentUserId == null
        ? conversation.buyer
        : conversation.counterpartFor(currentUserId!);
    final hasUnread = conversation.unread > 0;
    final preview = isTyping ? 'Sedang mengetik...' : (conversation.lastMessage ?? 'Belum ada pesan');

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
          padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 58,
                  height: 58,
                  child: ProductImage(imageUrl: conversation.product.imageUrl),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            conversation.product.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'PlusJakartaSans',
                              fontSize: 12,
                              height: 1.3,
                              fontWeight: FontWeight.w500,
                              color: AppColors.muted,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          formatChatTimestamp(conversation.activityAt),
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
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        if (isOnline) ...[
                          const OnlineDot(),
                          const SizedBox(width: 6),
                        ],
                        Flexible(
                          child: Text(
                            counterpart.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'PlusJakartaSans',
                              fontSize: 15,
                              height: 1.3,
                              fontWeight: hasUnread ? FontWeight.w800 : FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            preview,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'PlusJakartaSans',
                              fontSize: 13,
                              height: 1.35,
                              fontWeight: hasUnread ? FontWeight.w700 : FontWeight.w400,
                              fontStyle: isTyping ? FontStyle.italic : FontStyle.normal,
                              color: isTyping
                                  ? AppColors.accentDeep
                                  : (hasUnread ? AppColors.ink : AppColors.muted),
                            ),
                          ),
                        ),
                        if (hasUnread) ...[
                          const SizedBox(width: 8),
                          Padding(
                            padding: const EdgeInsets.only(top: 1),
                            child: CountBadge(count: conversation.unread),
                          ),
                          const SizedBox(width: 8),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Opsi percakapan',
                padding: EdgeInsets.zero,
                icon: const Icon(Icons.more_vert_rounded, size: 20, color: AppColors.muted),
                onSelected: (_) => onDelete(),
                itemBuilder: (menuContext) => const [
                  PopupMenuItem<String>(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.danger),
                        SizedBox(width: 8),
                        Text(
                          'Hapus percakapan',
                          style: TextStyle(color: AppColors.danger, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
