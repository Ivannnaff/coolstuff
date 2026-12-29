import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/api_exception.dart';
import '../models/chat_message.dart';
import '../models/conversation.dart';
import '../state/auth_provider.dart';
import '../state/chat_provider.dart';
import '../state/items_provider.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/badges.dart';
import '../widgets/product_image.dart';
import '../widgets/selectable_chip.dart';
import '../widgets/status_views.dart';
import 'product_detail_screen.dart';

const List<String> _buyerQuickReplies = [
  'Masih ada?',
  'Bisa nego?',
  'Bisa COD di mana?',
];

class ChatRoomScreen extends StatefulWidget {
  const ChatRoomScreen({super.key, required this.conversationId});

  final String conversationId;

  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen> {
  static const Duration _typingIdle = Duration(seconds: 2);

  late final ChatProvider _chat;
  final TextEditingController _composer = TextEditingController();
  final FocusNode _composerFocus = FocusNode();

  Timer? _typingTimer;
  bool _isTyping = false;

  @override
  void initState() {
    super.initState();
    _chat = context.read<ChatProvider>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _chat.setActiveConversation(widget.conversationId);
      _chat.loadMessages(widget.conversationId);
    });
  }

  @override
  void dispose() {
    _typingTimer?.cancel();
    if (_isTyping) {
      _isTyping = false;
      _chat.sendTyping(conversationId: widget.conversationId, isTyping: false);
    }
    _chat.clearActiveConversation(widget.conversationId);
    _composer.dispose();
    _composerFocus.dispose();
    super.dispose();
  }

  void _stopTyping() {
    _typingTimer?.cancel();
    _typingTimer = null;
    if (!_isTyping) {
      return;
    }
    _isTyping = false;
    _chat.sendTyping(conversationId: widget.conversationId, isTyping: false);
  }

  void _onComposerChanged(String value) {
    if (!mounted) {
      return;
    }
    setState(() {});
    final hasText = value.trim().isNotEmpty;
    if (!hasText) {
      _stopTyping();
      return;
    }
    if (!_chat.connected) {
      return;
    }
    if (!_isTyping) {
      _isTyping = true;
      _chat.sendTyping(conversationId: widget.conversationId, isTyping: true);
    }
    _typingTimer?.cancel();
    _typingTimer = Timer(_typingIdle, _stopTyping);
  }

  void _fillComposer(String text) {
    _composer.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    _composerFocus.requestFocus();
    _onComposerChanged(text);
  }

  void _send() {
    final text = _composer.text.trim();
    if (text.isEmpty || !_chat.connected) {
      return;
    }
    _composer.clear();
    _stopTyping();
    setState(() {});
    _chat.sendMessage(widget.conversationId, text);
  }

  Future<void> _confirmDeleteMessage(ChatMessage message) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Hapus pesan?',
      message: 'Pesan ini akan dihapus dari percakapan untuk kedua pihak.',
      confirmLabel: 'Hapus',
      destructive: true,
    );
    if (!confirmed || !mounted) {
      return;
    }
    try {
      await _chat.deleteMessage(widget.conversationId, message.id);
    } on ApiException catch (error) {
      if (mounted) {
        showAppSnackBar(context, error.message, isError: true);
      }
    } catch (_) {
      if (mounted) {
        showAppSnackBar(context, 'Tidak bisa menghapus pesan. Periksa koneksi lalu coba lagi.', isError: true);
      }
    }
  }

  Future<void> _deleteConversation() async {
    final conversation = _chat.conversationById(widget.conversationId);
    final userId = _chat.userId;
    final counterpartName = conversation == null || userId == null
        ? 'pengguna lain'
        : conversation.counterpartFor(userId).name;
    final confirmed = await showConfirmDialog(
      context,
      title: 'Hapus percakapan?',
      message: 'Semua pesan dengan $counterpartName tentang barang ini akan dihapus.',
      confirmLabel: 'Hapus',
      destructive: true,
    );
    if (!confirmed || !mounted) {
      return;
    }
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _chat.deleteConversation(widget.conversationId);
      if (!mounted) {
        return;
      }
      navigator.pop();
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(const SnackBar(content: Text('Percakapan dihapus.')));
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

  void _openProduct(ProductSummary product) {
    final item = context.read<ItemsProvider>().findById(product.id);
    if (item == null) {
      showAppSnackBar(context, 'Barang sudah tidak tersedia.', isError: true);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ProductDetailScreen(item: item)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final chat = context.watch<ChatProvider>();
    final user = context.watch<AuthProvider>().user;
    final conversation = chat.conversationById(widget.conversationId);

    if (conversation == null) {
      final stillLoading = chat.initialLoading ||
          (!chat.conversationsLoaded && chat.conversationsError == null);
      if (stillLoading) {
        return const Scaffold(
          body: SafeArea(
            child: Center(
              child: SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(strokeWidth: 2.4),
              ),
            ),
          ),
        );
      }
      return Scaffold(
        appBar: AppBar(title: const Text('Chat')),
        body: SafeArea(
          top: false,
          child: StatusView(
            icon: Icons.chat_bubble_outline_rounded,
            title: 'Percakapan tidak tersedia',
            message: 'Percakapan ini mungkin sudah dihapus atau barangnya sudah tidak ada.',
            actionLabel: 'Kembali',
            actionIcon: Icons.arrow_back_rounded,
            onAction: () => Navigator.of(context).maybePop(),
          ),
        ),
      );
    }

    final userId = user?.id;
    final isBuyer = user?.role.isBuyer ?? false;
    final counterpart = userId == null ? conversation.seller : conversation.counterpartFor(userId);
    final isOnline = chat.isOnline(counterpart.id);
    final isCounterpartTyping = chat.typingUserIds(conversation.id).isNotEmpty;
    final canSend = chat.connected && _composer.text.trim().isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              counterpart.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 16.5,
                height: 1.2,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 2),
            _PresenceLine(isTyping: isCounterpartTyping, isOnline: isOnline),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Opsi percakapan',
            onSelected: (_) => _deleteConversation(),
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
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            _ProductContextBar(
              product: conversation.product,
              onTap: () => _openProduct(conversation.product),
            ),
            if (!chat.connected) _ConnectionBanner(reconnectedBefore: chat.hasConnected),
            Expanded(
              child: _buildMessages(chat: chat, conversationId: conversation.id, isBuyer: isBuyer),
            ),
            _buildComposer(canSend: canSend),
          ],
        ),
      ),
    );
  }

  Widget _buildMessages({
    required ChatProvider chat,
    required String conversationId,
    required bool isBuyer,
  }) {
    final messages = chat.messagesFor(conversationId);
    final loading = chat.isLoadingMessages(conversationId) && messages == null;
    final error = chat.messageError(conversationId);

    if (loading) {
      return const Center(
        child: SizedBox(
          width: 26,
          height: 26,
          child: CircularProgressIndicator(strokeWidth: 2.4),
        ),
      );
    }
    if (error != null && (messages == null || messages.isEmpty)) {
      return ErrorStatusView(
        message: error,
        onRetry: () => _chat.loadMessages(conversationId),
      );
    }
    if (messages == null) {
      return const SizedBox.shrink();
    }

    final typing = chat.typingUserIds(conversationId).isNotEmpty;
    if (messages.isEmpty && !typing) {
      return _EmptyChatHint(isBuyer: isBuyer, onQuickReply: _fillComposer);
    }

    final entries = <_ChatEntry>[];
    DateTime? lastDay;
    for (final message in messages) {
      final local = message.createdAt.toLocal();
      final day = DateTime(local.year, local.month, local.day);
      if (lastDay == null || day != lastDay) {
        entries.add(_DayEntry(day));
        lastDay = day;
      }
      entries.add(_MessageEntry(message));
    }
    if (typing) {
      entries.add(const _TypingEntry());
    }
    final reversed = entries.reversed.toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxBubbleWidth = constraints.maxWidth * 0.78;
        return ListView.builder(
          reverse: true,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          itemCount: reversed.length,
          itemBuilder: (context, index) {
            final entry = reversed[index];
            switch (entry) {
              case _DayEntry(:final day):
                return _DaySeparator(day: day);
              case _TypingEntry():
                return _TypingBubble(maxWidth: maxBubbleWidth);
              case _MessageEntry(:final message):
                final isMine = message.senderId == _chat.userId;
                return _MessageBubble(
                  message: message,
                  isMine: isMine,
                  maxWidth: maxBubbleWidth,
                  onDelete: isMine && message.isDelivered && !message.isFailed
                      ? () => _confirmDeleteMessage(message)
                      : null,
                  onRetry: message.isFailed
                      ? () => _chat.retryMessage(conversationId, message.tempId ?? message.id)
                      : null,
                  onDiscard: message.isFailed
                      ? () => _chat.discardFailedMessage(conversationId, message.tempId ?? message.id)
                      : null,
                );
            }
          },
        );
      },
    );
  }

  Widget _buildComposer({required bool canSend}) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(22),
      borderSide: BorderSide.none,
    );
    final focusedBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(22),
      borderSide: const BorderSide(color: AppColors.accent, width: 1.4),
    );

    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                key: const ValueKey('chat-composer'),
                controller: _composer,
                focusNode: _composerFocus,
                minLines: 1,
                maxLines: 4,
                maxLength: 2000,
                keyboardType: TextInputType.multiline,
                textCapitalization: TextCapitalization.sentences,
                inputFormatters: [LengthLimitingTextInputFormatter(2000)],
                onChanged: _onComposerChanged,
                buildCounter: (
                  context, {
                  required int currentLength,
                  required bool isFocused,
                  required int? maxLength,
                }) =>
                    null,
                style: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 14.5,
                  height: 1.4,
                  color: AppColors.ink,
                ),
                decoration: InputDecoration(
                  hintText: 'Tulis pesan...',
                  isDense: true,
                  filled: true,
                  fillColor: AppColors.fill,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  border: border,
                  enabledBorder: border,
                  disabledBorder: border,
                  focusedBorder: focusedBorder,
                  errorBorder: border,
                  focusedErrorBorder: focusedBorder,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Tooltip(
              message: 'Kirim pesan',
              child: Semantics(
                button: true,
                enabled: canSend,
                label: 'Kirim pesan',
                child: Material(
                  color: canSend ? AppColors.accent : AppColors.fillStrong,
                  shape: const CircleBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: const ValueKey('chat-send'),
                    onTap: canSend ? _send : null,
                    customBorder: const CircleBorder(),
                    child: SizedBox(
                      width: 46,
                      height: 46,
                      child: Icon(
                        Icons.arrow_upward_rounded,
                        size: 22,
                        color: canSend ? Colors.white : AppColors.muted,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PresenceLine extends StatelessWidget {
  const _PresenceLine({required this.isTyping, required this.isOnline});

  final bool isTyping;
  final bool isOnline;

  @override
  Widget build(BuildContext context) {
    if (isTyping) {
      return const Text(
        'Sedang mengetik...',
        style: TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontSize: 12,
          height: 1.2,
          fontWeight: FontWeight.w600,
          color: AppColors.accentDeep,
        ),
      );
    }
    if (isOnline) {
      return const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          OnlineDot(size: 7),
          SizedBox(width: 5),
          Text(
            'Online',
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 12,
              height: 1.2,
              fontWeight: FontWeight.w600,
              color: AppColors.ink,
            ),
          ),
        ],
      );
    }
    return const Text(
      'Offline',
      style: TextStyle(
        fontFamily: 'PlusJakartaSans',
        fontSize: 12,
        height: 1.2,
        fontWeight: FontWeight.w500,
        color: AppColors.muted,
      ),
    );
  }
}

class _ProductContextBar extends StatelessWidget {
  const _ProductContextBar({required this.product, required this.onTap});

  final ProductSummary product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final outOfStock = product.stock <= 0;
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 40,
                  height: 40,
                  child: ProductImage(imageUrl: product.imageUrl),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 13.5,
                        height: 1.3,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      outOfStock
                          ? '${product.formattedPrice} · Stok habis'
                          : product.formattedPrice,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 12.5,
                        height: 1.3,
                        fontWeight: FontWeight.w600,
                        color: outOfStock ? AppColors.danger : AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              const Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}

class _ConnectionBanner extends StatelessWidget {
  const _ConnectionBanner({required this.reconnectedBefore});

  /// True when the socket was connected before, so the banner reads as
  /// connection lost instead of still connecting.
  final bool reconnectedBefore;

  @override
  Widget build(BuildContext context) {
    final lost = reconnectedBefore;
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        color: lost ? AppColors.dangerSoft : AppColors.fill,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              lost ? Icons.wifi_off_rounded : Icons.sync_rounded,
              size: 15,
              color: lost ? AppColors.danger : AppColors.muted,
            ),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                lost
                    ? 'Koneksi terputus. Pesan belum bisa dikirim.'
                    : 'Menghubungkan ke chat...',
                style: TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 12.5,
                  height: 1.3,
                  fontWeight: FontWeight.w600,
                  color: lost ? AppColors.danger : AppColors.muted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyChatHint extends StatelessWidget {
  const _EmptyChatHint({required this.isBuyer, required this.onQuickReply});

  final bool isBuyer;
  final ValueChanged<String> onQuickReply;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: constraints.maxHeight > 40 ? constraints.maxHeight - 40 : 0,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 320),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: const BoxDecoration(color: AppColors.fill, shape: BoxShape.circle),
                      child: const Icon(
                        Icons.waving_hand_outlined,
                        size: 24,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Mulai percakapan',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 16,
                        height: 1.3,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isBuyer
                          ? 'Tanyakan stok, kondisi barang, atau ajukan tawar harga.'
                          : 'Balas pertanyaan pembeli soal barang ini.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 13.5,
                        height: 1.5,
                        color: AppColors.muted,
                      ),
                    ),
                    if (isBuyer) ...[
                      const SizedBox(height: 16),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final reply in _buyerQuickReplies)
                            SelectableChip(
                              label: reply,
                              selected: false,
                              dense: true,
                              onSelected: () => onQuickReply(reply),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

sealed class _ChatEntry {
  const _ChatEntry();
}

class _DayEntry extends _ChatEntry {
  const _DayEntry(this.day);

  final DateTime day;
}

class _MessageEntry extends _ChatEntry {
  const _MessageEntry(this.message);

  final ChatMessage message;
}

class _TypingEntry extends _ChatEntry {
  const _TypingEntry();
}

class _DaySeparator extends StatelessWidget {
  const _DaySeparator({required this.day});

  final DateTime day;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: AppColors.fill,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            formatDayLabel(day),
            style: const TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 11.5,
              height: 1.25,
              fontWeight: FontWeight.w600,
              color: AppColors.muted,
            ),
          ),
        ),
      ),
    );
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble({required this.maxWidth});

  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Container(
          constraints: BoxConstraints(maxWidth: maxWidth),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(18),
              topRight: Radius.circular(18),
              bottomRight: Radius.circular(18),
              bottomLeft: Radius.circular(6),
            ),
            border: Border.all(color: AppColors.line),
          ),
          child: const Text(
            'Sedang mengetik...',
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 13.5,
              height: 1.4,
              fontStyle: FontStyle.italic,
              fontWeight: FontWeight.w500,
              color: AppColors.muted,
            ),
          ),
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.isMine,
    required this.maxWidth,
    this.onDelete,
    this.onRetry,
    this.onDiscard,
  });

  final ChatMessage message;
  final bool isMine;
  final double maxWidth;
  final VoidCallback? onDelete;
  final VoidCallback? onRetry;
  final VoidCallback? onDiscard;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.only(
      topLeft: const Radius.circular(18),
      topRight: const Radius.circular(18),
      bottomLeft: Radius.circular(isMine ? 18 : 6),
      bottomRight: Radius.circular(isMine ? 6 : 18),
    );
    final background = isMine ? AppColors.ink : AppColors.surface;
    final foreground = isMine ? Colors.white : AppColors.ink;
    final metaColor = isMine ? Colors.white.withValues(alpha: 0.72) : AppColors.muted;

    return Column(
      crossAxisAlignment: isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth > 120 ? maxWidth : 240),
            child: Material(
              color: background,
              shape: RoundedRectangleBorder(
                borderRadius: radius,
                side: isMine ? BorderSide.none : const BorderSide(color: AppColors.line),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onLongPress: onDelete,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 9, 14, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        message.text,
                        style: TextStyle(
                          fontFamily: 'PlusJakartaSans',
                          fontSize: 14.5,
                          height: 1.45,
                          color: foreground,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            formatClock(message.createdAt),
                            style: TextStyle(
                              fontFamily: 'PlusJakartaSans',
                              fontSize: 11,
                              height: 1.2,
                              fontWeight: FontWeight.w500,
                              color: metaColor,
                            ),
                          ),
                          if (isMine) ...[
                            const SizedBox(width: 4),
                            _MessageStatus(message: message, light: true),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (message.isFailed)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 2,
              children: [
                InkWell(
                  onTap: onRetry,
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.refresh_rounded, size: 15, color: AppColors.danger),
                        const SizedBox(width: 4),
                        Text(
                          'Gagal dikirim. Coba lagi',
                          style: TextStyle(
                            fontFamily: 'PlusJakartaSans',
                            fontSize: 12,
                            height: 1.25,
                            fontWeight: FontWeight.w600,
                            color: AppColors.danger,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                InkWell(
                  onTap: onDiscard,
                  borderRadius: BorderRadius.circular(8),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                    child: Text(
                      'Buang',
                      style: TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 12,
                        height: 1.25,
                        fontWeight: FontWeight.w700,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _MessageStatus extends StatelessWidget {
  const _MessageStatus({required this.message, required this.light});

  final ChatMessage message;

  /// True on the dark "mine" bubble, where pending icons use a lighter tone.
  final bool light;

  @override
  Widget build(BuildContext context) {
    final pendingColor = light ? Colors.white.withValues(alpha: 0.72) : AppColors.muted;
    switch (message.sendState) {
      case MessageSendState.sending:
        return Icon(Icons.schedule_rounded, size: 13, color: pendingColor, semanticLabel: 'Mengirim');
      case MessageSendState.failed:
        return Icon(
          Icons.error_outline_rounded,
          size: 13,
          color: light ? AppColors.accentOnInk : AppColors.danger,
          semanticLabel: 'Gagal dikirim',
        );
      case MessageSendState.sent:
        if (message.isRead) {
          return Icon(
            Icons.done_all_rounded,
            size: 15,
            color: light ? AppColors.accentOnInk : AppColors.accent,
            semanticLabel: 'Dibaca',
          );
        }
        return Icon(Icons.check_rounded, size: 15, color: pendingColor, semanticLabel: 'Terkirim');
    }
  }
}
