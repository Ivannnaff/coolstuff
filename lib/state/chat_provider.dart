import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/api_exception.dart';
import '../models/app_user.dart';
import '../models/chat_message.dart';
import '../models/conversation.dart';
import '../repositories/app_repository.dart';
import '../repositories/chat_event.dart';

class ChatProvider extends ChangeNotifier {
  ChatProvider(this._repository);

  final AppRepository _repository;

  AppUser? _user;
  int _sessionToken = 0;
  StreamSubscription<ChatEvent>? _subscription;
  final Map<String, Timer> _typingTimers = {};

  List<Conversation> _conversations = const [];
  bool _loadingConversations = false;
  bool _conversationsLoaded = false;
  String? _conversationsError;

  final Map<String, List<ChatMessage>> _messages = {};
  final Set<String> _loadingMessages = {};
  final Map<String, String> _messageErrors = {};
  final Set<String> _onlineUserIds = {};
  final Map<String, Set<String>> _typingByConversation = {};
  bool _connected = false;
  bool _everConnected = false;
  String? _activeConversationId;

  String? get userId => _user?.id;

  bool get connected => _connected;

  /// True once the realtime channel has connected at least once this session,
  /// which separates "connecting" from "connection lost" in the UI.
  bool get hasConnected => _everConnected;

  /// True before the first conversation fetch finishes.
  bool get initialLoading =>
      _user != null && !_conversationsLoaded && _conversationsError == null;

  bool get loadingConversations => _loadingConversations;

  bool get conversationsLoaded => _conversationsLoaded;

  String? get conversationsError => _conversationsError;

  List<Conversation> get conversations {
    final sorted = [..._conversations];
    sorted.sort((a, b) => b.activityAt.compareTo(a.activityAt));
    return sorted;
  }

  int get totalUnread =>
      _conversations.fold<int>(0, (sum, conversation) => sum + conversation.unread);

  Conversation? conversationById(String id) {
    for (final conversation in _conversations) {
      if (conversation.id == id) {
        return conversation;
      }
    }
    return null;
  }

  List<ChatMessage>? messagesFor(String conversationId) => _messages[conversationId];

  bool hasLoadedMessages(String conversationId) => _messages.containsKey(conversationId);

  bool isLoadingMessages(String conversationId) => _loadingMessages.contains(conversationId);

  String? messageError(String conversationId) => _messageErrors[conversationId];

  bool isOnline(String userId) => _onlineUserIds.contains(userId);

  Set<String> typingUserIds(String conversationId) {
    final typing = _typingByConversation[conversationId];
    if (typing == null) {
      return const {};
    }
    return typing.where((id) => id != _user?.id).toSet();
  }

  bool validateSession(AppUser? user) => user != null && (user.role.isBuyer || user.isActivated);

  /// Called from ChangeNotifierProxyProvider when the signed-in user changes.
  void updateSession(AppUser? user) {
    final nextId = user?.id;
    final wasUsable = _user != null && validateSession(_user);
    final isUsable = user != null && validateSession(user);
    if (nextId == _user?.id && wasUsable == isUsable) {
      _user = user;
      return;
    }
    _user = user;
    _sessionToken++;
    final token = _sessionToken;
    _resetState();
    final previousSubscription = _subscription;
    _subscription = null;
    if (previousSubscription != null) {
      unawaited(previousSubscription.cancel());
    }
    Future<void>.microtask(() async {
      await _repository.disconnectRealtime();
      if (token != _sessionToken) {
        return;
      }
      if (user != null && validateSession(user)) {
        await _start(token);
      }
    });
  }

  void _resetState() {
    for (final timer in _typingTimers.values) {
      timer.cancel();
    }
    _typingTimers.clear();
    _conversations = const [];
    _loadingConversations = _user != null;
    _conversationsLoaded = false;
    _conversationsError = null;
    _messages.clear();
    _loadingMessages.clear();
    _messageErrors.clear();
    _onlineUserIds.clear();
    _typingByConversation.clear();
    _activeConversationId = null;
    _connected = false;
    _everConnected = false;
  }

  Future<void> _start(int token) async {
    _subscription = _repository.events.listen((event) {
      if (token == _sessionToken) {
        _onEvent(event);
      }
    });
    await _loadConversations(token, initial: true);
    if (token != _sessionToken) {
      return;
    }
    try {
      await _repository.connectRealtime();
    } catch (_) {
      if (token == _sessionToken) {
        _connected = false;
        notifyListeners();
      }
    }
  }

  Future<void> _loadConversations(int token, {required bool initial}) async {
    if (token != _sessionToken) {
      return;
    }
    if (initial) {
      _loadingConversations = true;
      _conversationsError = null;
      notifyListeners();
    }
    try {
      final result = await _repository.fetchConversations();
      if (token != _sessionToken) {
        return;
      }
      _conversations = result;
      _conversationsLoaded = true;
      _conversationsError = null;
    } on ApiException catch (error) {
      if (token == _sessionToken && (initial || _conversations.isEmpty)) {
        _conversationsError = error.message;
      }
    } catch (_) {
      if (token == _sessionToken && (initial || _conversations.isEmpty)) {
        _conversationsError = 'Tidak bisa memuat percakapan. Periksa koneksi lalu coba lagi.';
      }
    } finally {
      if (token == _sessionToken) {
        _loadingConversations = false;
        notifyListeners();
      }
    }
  }

  Future<void> refreshConversations() => _loadConversations(_sessionToken, initial: false);

  Future<void> retryConversations() async {
    _conversationsLoaded = false;
    _conversationsError = null;
    await _loadConversations(_sessionToken, initial: true);
  }

  Future<Conversation> startConversation(String productId) async {
    final conversation = await _repository.openConversation(productId);
    _upsertConversation(conversation);
    notifyListeners();
    return conversation;
  }

  void setActiveConversation(String? conversationId) {
    _activeConversationId = conversationId;
  }

  void clearActiveConversation(String conversationId) {
    if (_activeConversationId == conversationId) {
      _activeConversationId = null;
    }
  }

  /// Loads history for a room. Safe to call again when (re)entering a room.
  Future<void> loadMessages(String conversationId) async {
    final token = _sessionToken;
    final alreadyLoaded = _messages.containsKey(conversationId);
    _messageErrors.remove(conversationId);
    if (!alreadyLoaded) {
      _loadingMessages.add(conversationId);
    }
    notifyListeners();
    try {
      final result = await _repository.fetchMessages(conversationId);
      if (token != _sessionToken) {
        return;
      }
      final pending = (_messages[conversationId] ?? const <ChatMessage>[])
          .where((message) => !message.isDelivered)
          .toList();
      _messages[conversationId] = [...result, ...pending];
      _replacePreviewFromMessages(conversationId);
      if (token == _sessionToken) {
        await _markReadInternal(conversationId, token);
      }
    } on ApiException catch (error) {
      if (token == _sessionToken) {
        _messageErrors[conversationId] = error.message;
      }
    } catch (_) {
      if (token == _sessionToken) {
        _messageErrors[conversationId] = 'Tidak bisa memuat pesan. Periksa koneksi lalu coba lagi.';
      }
    } finally {
      if (token == _sessionToken) {
        _loadingMessages.remove(conversationId);
        notifyListeners();
      }
    }
  }

  Future<void> _markReadInternal(String conversationId, int token) async {
    final conversation = conversationById(conversationId);
    final myId = _user?.id;
    if (conversation == null || myId == null) {
      return;
    }
    final list = _messages[conversationId];
    final hasUnreadMessages = list != null &&
        list.any((message) => message.senderId != myId && message.isDelivered && !message.isRead);
    if (conversation.unread == 0 && !hasUnreadMessages) {
      return;
    }
    final lastCounterpartId = _lastCounterpartDeliveredId(list, myId);
    _applyRead(conversationId, readerId: myId, upToMessageId: lastCounterpartId);
    _setUnread(conversationId, 0);
    notifyListeners();
    try {
      await _repository.markConversationRead(conversationId);
    } on ApiException catch (error) {
      if (token == _sessionToken && error.code == 'NOT_FOUND') {
        _removeConversationLocally(conversationId);
        notifyListeners();
      }
    } catch (_) {
      // The optimistic read state is reconciled on the next history fetch.
    }
  }

  String? _lastCounterpartDeliveredId(List<ChatMessage>? messages, String myId) {
    if (messages == null) {
      return null;
    }
    for (var i = messages.length - 1; i >= 0; i--) {
      final message = messages[i];
      if (message.isDelivered && message.senderId != myId) {
        return message.id;
      }
    }
    return null;
  }

  void _applyRead(
    String conversationId, {
    required String readerId,
    required String? upToMessageId,
  }) {
    final list = _messages[conversationId];
    if (list == null || upToMessageId == null) {
      return;
    }
    final index = list.indexWhere((message) => message.isDelivered && message.id == upToMessageId);
    if (index == -1) {
      return;
    }
    var changed = false;
    final updated = [...list];
    for (var i = 0; i <= index; i++) {
      final message = updated[i];
      if (message.senderId != readerId && !message.isRead) {
        updated[i] = message.copyWith(isRead: true);
        changed = true;
      }
    }
    if (changed) {
      _messages[conversationId] = updated;
    }
  }

  void sendMessage(String conversationId, String text) {
    final currentUser = _user;
    if (currentUser == null) {
      return;
    }
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      return;
    }
    final tempId = _repository.sendMessage(conversationId: conversationId, text: trimmed);
    final optimistic = ChatMessage(
      id: tempId,
      conversationId: conversationId,
      senderId: currentUser.id,
      text: trimmed,
      isRead: false,
      createdAt: DateTime.now().toUtc(),
      sendState: MessageSendState.sending,
      tempId: tempId,
    );
    _messages[conversationId] = [...?_messages[conversationId], optimistic];
    final conversation = conversationById(conversationId);
    if (conversation != null) {
      _upsertConversation(
        conversation.withPreview(trimmed, optimistic.createdAt, updatedAt: optimistic.createdAt),
      );
    }
    notifyListeners();
  }

  void retryMessage(String conversationId, String tempId) {
    final list = _messages[conversationId];
    if (list == null) {
      return;
    }
    final index = list.indexWhere(
      (message) => message.isFailed && (message.tempId == tempId || message.id == tempId),
    );
    if (index == -1) {
      return;
    }
    final failed = list[index];
    _messages[conversationId] = [...list]..removeAt(index);
    _replacePreviewFromMessages(conversationId);
    sendMessage(conversationId, failed.text);
  }

  void discardFailedMessage(String conversationId, String tempId) {
    final list = _messages[conversationId];
    if (list == null) {
      return;
    }
    final index = list.indexWhere(
      (message) => message.isFailed && (message.tempId == tempId || message.id == tempId),
    );
    if (index == -1) {
      return;
    }
    _messages[conversationId] = [...list]..removeAt(index);
    _replacePreviewFromMessages(conversationId);
    notifyListeners();
  }

  Future<void> deleteMessage(String conversationId, String messageId) async {
    final token = _sessionToken;
    await _repository.deleteMessage(conversationId, messageId);
    if (token != _sessionToken) {
      return;
    }
    _handleMessageDeleted(messageId: messageId, conversationId: conversationId, reloadIfUnknown: false);
  }

  Future<void> deleteConversation(String conversationId) async {
    final token = _sessionToken;
    await _repository.deleteConversation(conversationId);
    if (token != _sessionToken) {
      return;
    }
    _removeConversationLocally(conversationId);
    notifyListeners();
  }

  void sendTyping({required String conversationId, required bool isTyping}) {
    if (!_connected) {
      return;
    }
    _repository.sendTyping(conversationId: conversationId, isTyping: isTyping);
  }

  // ------------------------------------------------------------- events

  void _onEvent(ChatEvent event) {
    switch (event) {
      case RealtimeConnectedEvent():
        _connected = true;
        _everConnected = true;
        notifyListeners();
      case RealtimeDisconnectedEvent():
        _connected = false;
        notifyListeners();
      case PresenceInitEvent(:final onlineUserIds):
        _onlineUserIds
          ..clear()
          ..addAll(onlineUserIds);
        notifyListeners();
      case PresenceEvent(:final userId, :final isOnline):
        if (isOnline) {
          _onlineUserIds.add(userId);
        } else {
          _onlineUserIds.remove(userId);
        }
        notifyListeners();
      case MessageAckEvent(:final tempId, :final message):
        _handleAck(tempId, message);
      case MessageNewEvent(:final message):
        _handleNew(message);
      case TypingEvent(:final conversationId, :final userId, :final isTyping):
        _handleTyping(conversationId, userId, isTyping);
      case MessageReadEvent(:final conversationId, :final readerId, :final upToMessageId):
        _applyRead(conversationId, readerId: readerId, upToMessageId: upToMessageId);
        if (readerId == _user?.id) {
          _setUnread(conversationId, 0);
        }
        notifyListeners();
      case MessageDeletedEvent(:final conversationId, :final messageId):
        _handleMessageDeleted(conversationId: conversationId, messageId: messageId);
      case ConversationDeletedEvent(:final conversationId):
        _removeConversationLocally(conversationId);
        notifyListeners();
      case ChatErrorEvent(:final tempId):
        _handleError(tempId);
    }
  }

  void _handleAck(String tempId, ChatMessage message) {
    final list = _messages[message.conversationId];
    if (list != null) {
      final index = list.indexWhere(
        (item) => !item.isDelivered && (item.tempId == tempId || item.id == tempId),
      );
      if (index != -1) {
        final updated = [...list];
        updated[index] = message;
        _messages[message.conversationId] = updated;
      }
    }
    _clearTyping(message.conversationId, _user?.id);
    final conversation = conversationById(message.conversationId);
    if (conversation != null) {
      _upsertConversation(
        conversation.withPreview(message.text, message.createdAt, updatedAt: message.createdAt),
      );
    } else {
      unawaited(_loadConversations(_sessionToken, initial: false));
    }
    notifyListeners();
  }

  void _handleNew(ChatMessage message) {
    final myId = _user?.id;
    final list = _messages[message.conversationId];
    if (list != null && !list.any((item) => item.id == message.id)) {
      _messages[message.conversationId] = [...list, message];
    }
    _clearTyping(message.conversationId, message.senderId);
    final conversation = conversationById(message.conversationId);
    if (conversation == null) {
      unawaited(_loadConversations(_sessionToken, initial: false));
      notifyListeners();
      return;
    }
    final isMine = message.senderId == myId;
    var updated = conversation.withPreview(
      message.text,
      message.createdAt,
      updatedAt: message.createdAt,
    );
    final isActive = _activeConversationId == message.conversationId;
    if (!isMine && !isActive) {
      updated = updated.withUnread(updated.unread + 1);
    }
    _upsertConversation(updated);
    notifyListeners();
    if (!isMine && isActive) {
      unawaited(_markReadInternal(message.conversationId, _sessionToken));
    }
  }

  void _handleTyping(String conversationId, String userId, bool isTyping) {
    if (userId == _user?.id) {
      return;
    }
    final timerKey = '$conversationId::$userId';
    _typingTimers.remove(timerKey)?.cancel();
    final typing = _typingByConversation.putIfAbsent(conversationId, () => <String>{});
    if (isTyping) {
      typing.add(userId);
      _typingTimers[timerKey] = Timer(const Duration(seconds: 6), () {
        _typingTimers.remove(timerKey);
        _typingByConversation[conversationId]?.remove(userId);
        notifyListeners();
      });
    } else {
      typing.remove(userId);
    }
    notifyListeners();
  }

  void _clearTyping(String conversationId, String? userId) {
    if (userId == null) {
      return;
    }
    final timerKey = '$conversationId::$userId';
    _typingTimers.remove(timerKey)?.cancel();
    _typingByConversation[conversationId]?.remove(userId);
  }

  void _handleMessageDeleted({
    required String conversationId,
    required String messageId,
    bool reloadIfUnknown = true,
  }) {
    final list = _messages[conversationId];
    if (list == null) {
      if (reloadIfUnknown) {
        unawaited(_loadConversations(_sessionToken, initial: false));
      }
      return;
    }
    final updated = list.where((message) => message.id != messageId).toList();
    if (updated.length == list.length) {
      return;
    }
    _messages[conversationId] = updated;
    _replacePreviewFromMessages(conversationId);
    notifyListeners();
  }

  void _handleError(String? tempId) {
    if (tempId == null) {
      return;
    }
    for (final entry in _messages.entries) {
      final list = entry.value;
      final index = list.indexWhere(
        (message) => !message.isDelivered && (message.tempId == tempId || message.id == tempId),
      );
      if (index == -1) {
        continue;
      }
      final updated = [...list];
      updated[index] = updated[index].copyWith(sendState: MessageSendState.failed);
      _messages[entry.key] = updated;
      _replacePreviewFromMessages(entry.key);
      break;
    }
    notifyListeners();
  }

  void _removeConversationLocally(String conversationId) {
    _conversations = _conversations.where((conversation) => conversation.id != conversationId).toList();
    _messages.remove(conversationId);
    _loadingMessages.remove(conversationId);
    _messageErrors.remove(conversationId);
    _typingByConversation.remove(conversationId);
    final timerKeys = _typingTimers.keys.where((key) => key.startsWith('$conversationId::')).toList();
    for (final key in timerKeys) {
      _typingTimers.remove(key)?.cancel();
    }
    if (_activeConversationId == conversationId) {
      _activeConversationId = null;
    }
  }

  void _upsertConversation(Conversation conversation) {
    final index = _conversations.indexWhere((item) => item.id == conversation.id);
    if (index == -1) {
      _conversations = [..._conversations, conversation];
    } else {
      final updated = [..._conversations];
      updated[index] = conversation;
      _conversations = updated;
    }
  }

  void _setUnread(String conversationId, int unread) {
    final conversation = conversationById(conversationId);
    if (conversation != null && conversation.unread != unread) {
      _upsertConversation(conversation.withUnread(unread));
    }
  }

  /// Recomputes the preview from cached messages after a local delete.
  void _replacePreviewFromMessages(String conversationId) {
    final conversation = conversationById(conversationId);
    final list = _messages[conversationId];
    if (conversation == null || list == null) {
      return;
    }
    final visible = list.where((message) => !message.isFailed).toList();
    final last = visible.isEmpty ? null : visible.last;
    _upsertConversation(conversation.withPreview(last?.text, last?.createdAt));
  }

  @override
  void dispose() {
    for (final timer in _typingTimers.values) {
      timer.cancel();
    }
    _typingTimers.clear();
    unawaited(_subscription?.cancel());
    super.dispose();
  }
}
