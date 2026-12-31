import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import '../models/api_exception.dart';
import '../models/app_user.dart';
import '../models/auth_result.dart';
import '../models/chat_message.dart';
import '../models/conversation.dart';
import '../models/thrift_item.dart';
import 'app_repository.dart';
import 'chat_event.dart';

/// In-memory demo backend that follows docs/API_BACKEND.md. State is persisted
/// to SharedPreferences so a demo session survives an app restart.
class MockRepository implements AppRepository {
  MockRepository._(this._prefs, this._store);

  static const String _storageKey = 'coolstuff_mock_db_v1';
  static const int _storeVersion = 2;
  static const Duration _otpTtl = Duration(minutes: 10);
  static const Duration _otpCooldown = Duration(seconds: 60);
  static const int _otpMaxAttempts = 5;
  static const Duration _sendDelay = Duration(milliseconds: 450);

  static final RegExp _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  final SharedPreferences _prefs;
  final _MockStore _store;
  final StreamController<ChatEvent> _events = StreamController<ChatEvent>.broadcast();
  final Set<Timer> _timers = {};
  String? _connectedUserId;
  int _tempCounter = 0;

  static Future<MockRepository> create() async {
    final prefs = await SharedPreferences.getInstance();
    _MockStore? store;
    final raw = prefs.getString(_storageKey);
    if (raw != null) {
      try {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        if (decoded['version'] == _storeVersion) {
          store = _MockStore.fromJson(decoded);
        }
      } catch (_) {
        store = null;
      }
    }
    return MockRepository._(prefs, store ?? _MockStore.seed());
  }

  /// Wipes demo data and sessions, then restores the initial seed.
  Future<void> resetDemoData() async {
    await disconnectRealtime();
    final fresh = _MockStore.seed();
    _store.replaceWith(fresh);
    final wishlistKeys = _prefs.getKeys().where((key) => key.startsWith('coolstuff_wishlist_')).toList();
    for (final key in wishlistKeys) {
      await _prefs.remove(key);
    }
    await _persist();
  }

  DateTime _now() => DateTime.now().toUtc();

  Future<void> _persist() async {
    await _prefs.setString(_storageKey, jsonEncode(_store.toJson()));
  }

  _MockUser? _findByEmail(String email) {
    final normalized = email.trim().toLowerCase();
    for (final user in _store.users) {
      if (user.user.email == normalized) {
        return user;
      }
    }
    return null;
  }

  AppUser _requireSessionUser() {
    final sessionId = _store.sessionUserId;
    if (sessionId != null) {
      for (final user in _store.users) {
        if (user.user.id == sessionId) {
          return user.user;
        }
      }
    }
    throw const ApiException('UNAUTHORIZED', 'Sesi berakhir. Silakan masuk lagi.');
  }

  String _startSession(AppUser user) {
    final token = 'mock-${user.id}-${DateTime.now().microsecondsSinceEpoch}';
    _store.token = token;
    _store.sessionUserId = user.id;
    return token;
  }

  // ---------------------------------------------------------------- auth

  @override
  Future<AppUser?> restoreSession() async {
    final sessionId = _store.sessionUserId;
    if (_store.token == null || sessionId == null) {
      return null;
    }
    for (final user in _store.users) {
      if (user.user.id == sessionId) {
        return user.user;
      }
    }
    await logout();
    return null;
  }

  @override
  Future<AuthResult> login({required String email, required String password}) async {
    final account = _findByEmail(email);
    if (account == null || account.password != password) {
      throw const ApiException('INVALID_CREDENTIALS', 'Email atau password salah.');
    }
    final token = _startSession(account.user);
    await _persist();
    return AuthResult(token: token, user: account.user);
  }

  @override
  Future<AuthResult> register({
    required String name,
    required String email,
    required String password,
    required UserRole role,
  }) async {
    final trimmedName = name.trim();
    final normalizedEmail = email.trim().toLowerCase();
    final fields = <String, String>{};
    if (trimmedName.length < 2 || trimmedName.length > 60) {
      fields['name'] = 'Nama harus 2 sampai 60 karakter';
    }
    if (!_emailPattern.hasMatch(normalizedEmail)) {
      fields['email'] = 'Format email belum valid';
    }
    if (password.length < 8 || password.length > 72) {
      fields['password'] = 'Password harus 8 sampai 72 karakter';
    }
    if (fields.isNotEmpty) {
      throw ApiException(
        'VALIDATION_ERROR',
        'Data pendaftaran tidak valid.',
        fieldErrors: fields,
      );
    }
    if (_findByEmail(normalizedEmail) != null) {
      throw const ApiException(
        'EMAIL_TAKEN',
        'Email sudah terdaftar. Gunakan email lain atau langsung masuk.',
      );
    }

    final isSeller = role == UserRole.seller;
    final user = AppUser(
      id: 'u${++_store.userSeq}',
      name: trimmedName,
      email: normalizedEmail,
      role: role,
      isActivated: !isSeller,
      createdAt: _now(),
    );
    final account = _MockUser(user: user, password: password);
    if (isSeller) {
      _issueOtp(account, _now());
    }
    _store.users.add(account);
    final token = _startSession(user);
    await _persist();
    return AuthResult(token: token, user: user, otpSent: isSeller);
  }

  void _issueOtp(_MockUser account, DateTime now) {
    account.otpCode = kDemoOtpCode;
    account.otpExpiresAt = now.add(_otpTtl);
    account.otpAttempts = 0;
    account.otpLastSentAt = now;
  }

  void _clearOtp(_MockUser account) {
    account.otpCode = null;
    account.otpExpiresAt = null;
    account.otpAttempts = 0;
  }

  @override
  Future<void> resendOtp(String email) async {
    final account = _findByEmail(email);
    if (account == null || !account.user.role.isSeller || account.user.isActivated) {
      return;
    }
    final now = _now();
    final lastSent = account.otpLastSentAt;
    if (lastSent != null) {
      final elapsed = now.difference(lastSent);
      if (elapsed < _otpCooldown) {
        final retryAfter = _otpCooldown.inSeconds - elapsed.inSeconds;
        throw ApiException(
          'OTP_COOLDOWN',
          'Tunggu $retryAfter detik sebelum meminta kode baru.',
          retryAfterSeconds: retryAfter < 1 ? 1 : retryAfter,
        );
      }
    }
    _issueOtp(account, now);
    await _persist();
  }

  @override
  Future<AuthResult> verifyOtp({required String email, required String code}) async {
    final account = _findByEmail(email);
    if (account == null) {
      throw const ApiException('NOT_FOUND', 'Email tidak terdaftar.');
    }
    if (account.user.isActivated) {
      throw const ApiException('ALREADY_ACTIVATED', 'Akun sudah aktif. Silakan masuk.');
    }
    final now = _now();
    final expiresAt = account.otpExpiresAt;
    if (account.otpCode == null || expiresAt == null || !now.isBefore(expiresAt)) {
      _clearOtp(account);
      await _persist();
      throw const ApiException(
        'OTP_EXPIRED',
        'Kode OTP sudah kedaluwarsa. Minta kode baru.',
      );
    }
    if (account.otpAttempts >= _otpMaxAttempts) {
      _clearOtp(account);
      await _persist();
      throw const ApiException(
        'TOO_MANY_ATTEMPTS',
        'Kode salah 5 kali. Minta kode OTP baru.',
      );
    }
    if (code.trim() != account.otpCode) {
      account.otpAttempts += 1;
      if (account.otpAttempts >= _otpMaxAttempts) {
        _clearOtp(account);
        await _persist();
        throw const ApiException(
          'TOO_MANY_ATTEMPTS',
          'Kode salah 5 kali. Minta kode OTP baru.',
        );
      }
      final remaining = _otpMaxAttempts - account.otpAttempts;
      await _persist();
      throw ApiException('INVALID_OTP', 'Kode OTP salah. Sisa percobaan $remaining.');
    }

    final activated = account.user.copyWith(isActivated: true);
    account.user = activated;
    _clearOtp(account);
    final token = _startSession(activated);
    await _persist();
    return AuthResult(token: token, user: activated);
  }

  @override
  Future<void> logout() async {
    await disconnectRealtime();
    _store.token = null;
    _store.sessionUserId = null;
    await _persist();
  }

  // ------------------------------------------------------------ products

  @override
  Future<List<String>> fetchCategories() async => List<String>.unmodifiable(kCategories);

  @override
  Future<List<ThriftItem>> fetchProducts({
    String? search,
    String? category,
    String? condition,
    String? sellerId,
  }) async {
    final query = search?.trim().toLowerCase() ?? '';
    final result = _store.products.where((item) {
      if (query.isNotEmpty && !item.title.toLowerCase().contains(query)) {
        return false;
      }
      if (category != null && item.category != category) {
        return false;
      }
      if (condition != null && item.condition != condition) {
        return false;
      }
      if (sellerId != null && item.sellerId != sellerId) {
        return false;
      }
      return true;
    }).toList();
    result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return result;
  }

  ThriftItem _findProduct(String id) {
    for (final item in _store.products) {
      if (item.id == id) {
        return item;
      }
    }
    throw const ApiException('NOT_FOUND', 'Barang tidak ditemukan.');
  }

  @override
  Future<ThriftItem> fetchProduct(String id) async => _findProduct(id);

  AppUser _requireActiveSeller() {
    final user = _requireSessionUser();
    if (!user.role.isSeller) {
      throw const ApiException('FORBIDDEN', 'Hanya penjual yang bisa mengelola barang.');
    }
    if (!user.isActivated) {
      throw const ApiException(
        'SELLER_NOT_ACTIVATED',
        'Aktifkan akun penjual dengan kode OTP sebelum menambah barang.',
      );
    }
    return user;
  }

  Map<String, String> _validateDraft(ProductDraft draft) {
    final fields = <String, String>{};
    final title = draft.title.trim();
    final description = draft.description.trim();
    final size = draft.size.trim();
    if (title.length < 3 || title.length > 80) {
      fields['title'] = 'Judul harus 3 sampai 80 karakter';
    }
    if (description.length < 10 || description.length > 1000) {
      fields['description'] = 'Deskripsi harus 10 sampai 1000 karakter';
    }
    if (draft.price <= 0) {
      fields['price'] = 'Harga thrift harus lebih dari 0';
    }
    if (draft.originalPrice <= 0) {
      fields['originalPrice'] = 'Harga asli harus lebih dari 0';
    } else if (draft.originalPrice < draft.price) {
      fields['originalPrice'] = 'Harga asli tidak boleh kurang dari harga thrift';
    }
    final uri = Uri.tryParse(draft.imageUrl.trim());
    final validUrl = uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
    if (draft.imageUrl.trim().isEmpty) {
      fields['imageUrl'] = 'URL gambar wajib diisi';
    } else if (draft.imageUrl.trim().length > 500) {
      fields['imageUrl'] = 'URL gambar maksimal 500 karakter';
    } else if (!validUrl) {
      fields['imageUrl'] = 'URL gambar harus diawali http:// atau https://';
    }
    if (draft.imageAspectRatio < kMinAspectRatio || draft.imageAspectRatio > kMaxAspectRatio) {
      fields['imageAspectRatio'] = 'Rasio gambar harus 0,75 sampai 1,3';
    }
    if (!kCategories.contains(draft.category)) {
      fields['category'] = 'Pilih kategori yang tersedia';
    }
    if (!kConditions.contains(draft.condition)) {
      fields['condition'] = 'Pilih kondisi barang';
    }
    if (size.isEmpty || size.length > 16) {
      fields['size'] = 'Ukuran harus 1 sampai 16 karakter';
    }
    if (draft.stock < 0 || draft.stock > 999) {
      fields['stock'] = 'Stok harus 0 sampai 999';
    }
    return fields;
  }

  @override
  Future<ThriftItem> createProduct(ProductDraft draft) async {
    final user = _requireActiveSeller();
    final fields = _validateDraft(draft);
    if (fields.isNotEmpty) {
      throw ApiException(
        'VALIDATION_ERROR',
        'Data barang tidak valid.',
        fieldErrors: fields,
      );
    }
    final now = _now();
    final item = ThriftItem(
      id: 'p${++_store.productSeq}',
      title: draft.title.trim(),
      description: draft.description.trim(),
      price: draft.price,
      originalPrice: draft.originalPrice,
      imageUrl: draft.imageUrl.trim(),
      imageAspectRatio: draft.imageAspectRatio,
      category: draft.category,
      condition: draft.condition,
      size: draft.size.trim(),
      stock: draft.stock,
      sellerId: user.id,
      sellerName: user.name,
      createdAt: now,
      updatedAt: now,
    );
    _store.products.add(item);
    await _persist();
    return item;
  }

  @override
  Future<ThriftItem> updateProduct(String id, ProductDraft draft) async {
    final user = _requireActiveSeller();
    final index = _store.products.indexWhere((item) => item.id == id);
    if (index == -1) {
      throw const ApiException('NOT_FOUND', 'Barang tidak ditemukan.');
    }
    final existing = _store.products[index];
    if (existing.sellerId != user.id) {
      throw const ApiException('FORBIDDEN', 'Kamu hanya bisa mengubah barang milikmu sendiri.');
    }
    final fields = _validateDraft(draft);
    if (fields.isNotEmpty) {
      throw ApiException(
        'VALIDATION_ERROR',
        'Data barang tidak valid.',
        fieldErrors: fields,
      );
    }
    final updated = existing.copyWith(
      title: draft.title.trim(),
      description: draft.description.trim(),
      price: draft.price,
      originalPrice: draft.originalPrice,
      imageUrl: draft.imageUrl.trim(),
      imageAspectRatio: draft.imageAspectRatio,
      category: draft.category,
      condition: draft.condition,
      size: draft.size.trim(),
      stock: draft.stock,
      updatedAt: _now(),
    );
    _store.products[index] = updated;
    final summary = _summaryOf(updated);
    for (var i = 0; i < _store.conversations.length; i++) {
      final conversation = _store.conversations[i];
      if (conversation.product.id == updated.id) {
        _store.conversations[i] = conversation.withProduct(summary);
      }
    }
    await _persist();
    return updated;
  }

  @override
  Future<void> deleteProduct(String id) async {
    final user = _requireActiveSeller();
    final index = _store.products.indexWhere((item) => item.id == id);
    if (index == -1) {
      throw const ApiException('NOT_FOUND', 'Barang tidak ditemukan.');
    }
    if (_store.products[index].sellerId != user.id) {
      throw const ApiException('FORBIDDEN', 'Kamu hanya bisa menghapus barang milikmu sendiri.');
    }
    final removedConversationIds = _store.conversations
        .where((conversation) => conversation.product.id == id)
        .map((conversation) => conversation.id)
        .toList();
    _store.products.removeAt(index);
    _store.conversations.removeWhere((conversation) => removedConversationIds.contains(conversation.id));
    _store.messages.removeWhere((message) => removedConversationIds.contains(message.conversationId));
    await _persist();
    for (final conversationId in removedConversationIds) {
      _events.add(ConversationDeletedEvent(conversationId));
    }
  }

  // ------------------------------------------------------- conversations

  ProductSummary _summaryOf(ThriftItem item) {
    return ProductSummary(
      id: item.id,
      title: item.title,
      price: item.price,
      imageUrl: item.imageUrl,
      imageAspectRatio: item.imageAspectRatio,
      stock: item.stock,
    );
  }

  /// Derives preview fields and unread count from stored messages, matching
  /// the server rule that conversations never hold stale summaries.
  Conversation _viewFor(Conversation conversation, String? viewerId) {
    final messages = _store.messages
        .where((message) => message.conversationId == conversation.id)
        .toList();
    final last = messages.isEmpty ? null : messages.last;
    final unread = viewerId == null
        ? 0
        : messages.where((message) => message.senderId != viewerId && !message.isRead).length;
    return Conversation(
      id: conversation.id,
      product: conversation.product,
      buyer: conversation.buyer,
      seller: conversation.seller,
      lastMessage: last?.text,
      lastMessageAt: last?.createdAt,
      unread: unread,
      createdAt: conversation.createdAt,
      updatedAt: last?.createdAt ?? conversation.updatedAt,
    );
  }

  Conversation _requireConversation(String conversationId, AppUser user) {
    Conversation? conversation;
    for (final item in _store.conversations) {
      if (item.id == conversationId) {
        conversation = item;
        break;
      }
    }
    if (conversation == null) {
      throw const ApiException('NOT_FOUND', 'Percakapan tidak ditemukan.');
    }
    if (!conversation.hasParticipant(user.id)) {
      throw const ApiException('FORBIDDEN', 'Kamu bukan peserta percakapan ini.');
    }
    return conversation;
  }

  @override
  Future<List<Conversation>> fetchConversations() async {
    final user = _requireSessionUser();
    final result = _store.conversations
        .where((conversation) => conversation.hasParticipant(user.id))
        .map((conversation) => _viewFor(conversation, user.id))
        .toList();
    result.sort((a, b) => b.activityAt.compareTo(a.activityAt));
    return result;
  }

  @override
  Future<Conversation> openConversation(String productId) async {
    final user = _requireSessionUser();
    if (user.role != UserRole.buyer) {
      throw const ApiException('FORBIDDEN', 'Hanya pembeli yang bisa memulai percakapan.');
    }
    final product = _findProduct(productId);
    if (product.sellerId == user.id) {
      throw const ApiException('FORBIDDEN', 'Kamu tidak bisa memulai percakapan untuk barang sendiri.');
    }
    for (final conversation in _store.conversations) {
      if (conversation.buyer.id == user.id && conversation.product.id == productId) {
        return _viewFor(conversation, user.id);
      }
    }
    if (product.stock <= 0) {
      throw const ApiException('PRODUCT_OUT_OF_STOCK', 'Stok barang ini sedang habis.');
    }
    final now = _now();
    final conversation = Conversation(
      id: 'c${++_store.conversationSeq}',
      product: _summaryOf(product),
      buyer: ChatParticipant(id: user.id, name: user.name),
      seller: ChatParticipant(id: product.sellerId, name: product.sellerName),
      lastMessage: null,
      lastMessageAt: null,
      unread: 0,
      createdAt: now,
      updatedAt: now,
    );
    _store.conversations.add(conversation);
    await _persist();
    return _viewFor(conversation, user.id);
  }

  @override
  Future<List<ChatMessage>> fetchMessages(String conversationId) async {
    final user = _requireSessionUser();
    _requireConversation(conversationId, user);
    return _store.messages
        .where((message) => message.conversationId == conversationId)
        .toList();
  }

  @override
  Future<void> markConversationRead(String conversationId) async {
    final user = _requireSessionUser();
    _requireConversation(conversationId, user);
    String? lastFromCounterpart;
    var changed = false;
    for (var i = 0; i < _store.messages.length; i++) {
      final message = _store.messages[i];
      if (message.conversationId != conversationId || message.senderId == user.id) {
        continue;
      }
      lastFromCounterpart = message.id;
      if (!message.isRead) {
        _store.messages[i] = message.copyWith(isRead: true);
        changed = true;
      }
    }
    if (changed) {
      await _persist();
    }
    _events.add(
      MessageReadEvent(
        conversationId: conversationId,
        readerId: user.id,
        upToMessageId: lastFromCounterpart,
      ),
    );
  }

  @override
  Future<void> deleteConversation(String conversationId) async {
    final user = _requireSessionUser();
    _requireConversation(conversationId, user);
    _store.conversations.removeWhere((conversation) => conversation.id == conversationId);
    _store.messages.removeWhere((message) => message.conversationId == conversationId);
    await _persist();
    _events.add(ConversationDeletedEvent(conversationId));
  }

  @override
  Future<void> deleteMessage(String conversationId, String messageId) async {
    final user = _requireSessionUser();
    _requireConversation(conversationId, user);
    final index = _store.messages.indexWhere(
      (message) => message.id == messageId && message.conversationId == conversationId,
    );
    if (index == -1) {
      throw const ApiException('NOT_FOUND', 'Pesan tidak ditemukan.');
    }
    if (_store.messages[index].senderId != user.id) {
      throw const ApiException('FORBIDDEN', 'Kamu hanya bisa menghapus pesanmu sendiri.');
    }
    _store.messages.removeAt(index);
    await _persist();
    _events.add(MessageDeletedEvent(conversationId: conversationId, messageId: messageId));
  }

  // ---------------------------------------------------------- realtime

  @override
  Stream<ChatEvent> get events => _events.stream;

  @override
  Future<void> connectRealtime() async {
    final user = _requireSessionUser();
    if (user.role.isSeller && !user.isActivated) {
      throw const ApiException(
        'SELLER_NOT_ACTIVATED',
        'Aktifkan akun penjual sebelum terhubung ke chat.',
      );
    }
    _connectedUserId = user.id;
    final online = <String>{'u1', 'u2', user.id};
    Future<void>.microtask(() {
      if (_connectedUserId != user.id) {
        return;
      }
      _events.add(const RealtimeConnectedEvent());
      _events.add(PresenceInitEvent(online));
    });
  }

  @override
  Future<void> disconnectRealtime() async {
    _connectedUserId = null;
    for (final timer in _timers) {
      timer.cancel();
    }
    _timers.clear();
  }

  @override
  String sendMessage({required String conversationId, required String text}) {
    final user = _requireSessionUser();
    final tempId = 'tmp-${DateTime.now().microsecondsSinceEpoch}-${_tempCounter++}';
    late final Timer timer;
    timer = Timer(_sendDelay, () {
      _timers.remove(timer);
      _deliverMessage(
        userId: user.id,
        conversationId: conversationId,
        text: text,
        tempId: tempId,
      );
    });
    _timers.add(timer);
    return tempId;
  }

  void _deliverMessage({
    required String userId,
    required String conversationId,
    required String text,
    required String tempId,
  }) {
    try {
      if (_connectedUserId != userId) {
        throw const ApiException('UNAUTHORIZED', 'Koneksi terputus. Pesan belum terkirim.');
      }
      AppUser? sender;
      for (final account in _store.users) {
        if (account.user.id == userId) {
          sender = account.user;
          break;
        }
      }
      if (sender == null) {
        throw const ApiException('UNAUTHORIZED', 'Sesi berakhir. Silakan masuk lagi.');
      }
      _requireConversation(conversationId, sender);
      final trimmed = text.trim();
      if (trimmed.isEmpty || trimmed.length > 2000) {
        throw const ApiException('VALIDATION_ERROR', 'Pesan harus 1 sampai 2000 karakter.');
      }
      final message = ChatMessage(
        id: 'm${++_store.messageSeq}',
        conversationId: conversationId,
        senderId: userId,
        text: trimmed,
        isRead: false,
        createdAt: _now(),
      );
      _store.messages.add(message);
      unawaited(_persist());
      _events.add(MessageAckEvent(tempId: tempId, message: message));
    } on ApiException catch (error) {
      _events.add(
        ChatErrorEvent(
          code: error.code,
          message: error.message,
          requestType: 'message:send',
          tempId: tempId,
        ),
      );
    }
  }

  @override
  void sendTyping({required String conversationId, required bool isTyping}) {
    // A single device runs the mock backend, so there is no second socket to
    // receive typing events. The API repository forwards them over WebSocket.
  }
}

class _MockUser {
  _MockUser({
    required this.user,
    required this.password,
    this.otpCode,
    this.otpExpiresAt,
    this.otpAttempts = 0,
    this.otpLastSentAt,
  });

  factory _MockUser.fromJson(Map<String, dynamic> json) {
    return _MockUser(
      user: AppUser.fromJson(json['user'] as Map<String, dynamic>),
      password: json['password'] as String,
      otpCode: json['otpCode'] as String?,
      otpExpiresAt: _parseDate(json['otpExpiresAt']),
      otpAttempts: (json['otpAttempts'] as num?)?.toInt() ?? 0,
      otpLastSentAt: _parseDate(json['otpLastSentAt']),
    );
  }

  AppUser user;
  String password;
  String? otpCode;
  DateTime? otpExpiresAt;
  int otpAttempts;
  DateTime? otpLastSentAt;

  Map<String, dynamic> toJson() {
    return {
      'user': user.toJson(),
      'password': password,
      'otpCode': otpCode,
      'otpExpiresAt': otpExpiresAt?.toUtc().toIso8601String(),
      'otpAttempts': otpAttempts,
      'otpLastSentAt': otpLastSentAt?.toUtc().toIso8601String(),
    };
  }
}

class _MockStore {
  _MockStore({
    required this.users,
    required this.products,
    required this.conversations,
    required this.messages,
    required this.productSeq,
    required this.conversationSeq,
    required this.messageSeq,
    required this.userSeq,
    this.token,
    this.sessionUserId,
  });

  factory _MockStore.seed() {
    final now = DateTime.now().toUtc();
    final users = [
      _MockUser(
        user: AppUser(
          id: 'u1',
          name: 'Budi Santoso',
          email: 'pembeli@coolstuff.com',
          role: UserRole.buyer,
          isActivated: true,
          createdAt: DateTime.utc(2026, 12, 1, 8),
        ),
        password: kDemoPassword,
      ),
      _MockUser(
        user: AppUser(
          id: 'u2',
          name: 'Seller Cool',
          email: 'penjual@coolstuff.com',
          role: UserRole.seller,
          isActivated: true,
          createdAt: DateTime.utc(2026, 12, 1, 8),
        ),
        password: kDemoPassword,
      ),
      _MockUser(
        user: AppUser(
          id: 'u3',
          name: 'Calon Penjual',
          email: 'calon@coolstuff.com',
          role: UserRole.seller,
          isActivated: false,
          createdAt: DateTime.utc(2026, 12, 28, 8),
        ),
        password: kDemoPassword,
      ),
    ];

    final products = _seedProducts();
    final firstProduct = products.first;
    final conversationCreatedAt = now.subtract(const Duration(hours: 2));
    final conversation = Conversation(
      id: 'c1',
      product: ProductSummary(
        id: firstProduct.id,
        title: firstProduct.title,
        price: firstProduct.price,
        imageUrl: firstProduct.imageUrl,
        imageAspectRatio: firstProduct.imageAspectRatio,
        stock: firstProduct.stock,
      ),
      buyer: const ChatParticipant(id: 'u1', name: 'Budi Santoso'),
      seller: const ChatParticipant(id: 'u2', name: 'Seller Cool'),
      lastMessage: null,
      lastMessageAt: null,
      unread: 0,
      createdAt: conversationCreatedAt,
      updatedAt: conversationCreatedAt,
    );
    final messages = [
      ChatMessage(
        id: 'm1',
        conversationId: 'c1',
        senderId: 'u1',
        text: "Halo, jaket denim Levi's ini masih ada?",
        isRead: true,
        createdAt: conversationCreatedAt,
      ),
      ChatMessage(
        id: 'm2',
        conversationId: 'c1',
        senderId: 'u2',
        text: 'Masih ada, kak. Kondisi mulus, semua kancing lengkap.',
        isRead: true,
        createdAt: conversationCreatedAt.add(const Duration(minutes: 5)),
      ),
      ChatMessage(
        id: 'm3',
        conversationId: 'c1',
        senderId: 'u1',
        text: 'Boleh nego sedikit, kak?',
        isRead: false,
        createdAt: now.subtract(const Duration(minutes: 12)),
      ),
    ];

    return _MockStore(
      users: users,
      products: products,
      conversations: [conversation],
      messages: messages,
      productSeq: 6,
      conversationSeq: 1,
      messageSeq: 3,
      userSeq: 3,
    );
  }

  factory _MockStore.fromJson(Map<String, dynamic> json) {
    return _MockStore(
      users: (json['users'] as List<dynamic>)
          .map((entry) => _MockUser.fromJson(entry as Map<String, dynamic>))
          .toList(),
      products: (json['products'] as List<dynamic>)
          .map((entry) => ThriftItem.fromJson(entry as Map<String, dynamic>))
          .toList(),
      conversations: (json['conversations'] as List<dynamic>)
          .map((entry) => Conversation.fromJson(entry as Map<String, dynamic>))
          .toList(),
      messages: (json['messages'] as List<dynamic>)
          .map((entry) => ChatMessage.fromJson(entry as Map<String, dynamic>))
          .toList(),
      productSeq: (json['productSeq'] as num).toInt(),
      conversationSeq: (json['conversationSeq'] as num).toInt(),
      messageSeq: (json['messageSeq'] as num).toInt(),
      userSeq: (json['userSeq'] as num).toInt(),
      token: json['token'] as String?,
      sessionUserId: json['sessionUserId'] as String?,
    );
  }

  List<_MockUser> users;
  List<ThriftItem> products;
  List<Conversation> conversations;
  List<ChatMessage> messages;
  int productSeq;
  int conversationSeq;
  int messageSeq;
  int userSeq;
  String? token;
  String? sessionUserId;

  void replaceWith(_MockStore other) {
    users = other.users;
    products = other.products;
    conversations = other.conversations;
    messages = other.messages;
    productSeq = other.productSeq;
    conversationSeq = other.conversationSeq;
    messageSeq = other.messageSeq;
    userSeq = other.userSeq;
    token = other.token;
    sessionUserId = other.sessionUserId;
  }

  Map<String, dynamic> toJson() {
    return {
      'version': MockRepository._storeVersion,
      'users': users.map((entry) => entry.toJson()).toList(),
      'products': products.map((entry) => entry.toJson()).toList(),
      'conversations': conversations.map((entry) => entry.toJson()).toList(),
      'messages': messages.map((entry) => entry.toJson()).toList(),
      'productSeq': productSeq,
      'conversationSeq': conversationSeq,
      'messageSeq': messageSeq,
      'userSeq': userSeq,
      'token': token,
      'sessionUserId': sessionUserId,
    };
  }
}

DateTime? _parseDate(Object? value) {
  if (value is! String || value.isEmpty) {
    return null;
  }
  return DateTime.parse(value).toUtc();
}

List<ThriftItem> _seedProducts() {
  ThriftItem item({
    required String id,
    required String title,
    required String description,
    required int price,
    required int originalPrice,
    required String imageUrl,
    required double aspectRatio,
    required String category,
    required String condition,
    required String size,
    required int stock,
    required DateTime createdAt,
  }) {
    return ThriftItem(
      id: id,
      title: title,
      description: description,
      price: price,
      originalPrice: originalPrice,
      imageUrl: imageUrl,
      imageAspectRatio: aspectRatio,
      category: category,
      condition: condition,
      size: size,
      stock: stock,
      sellerId: 'u2',
      sellerName: 'Seller Cool',
      createdAt: createdAt,
      updatedAt: createdAt,
    );
  }

  return [
    item(
      id: 'p1',
      title: "Jaket Denim Levi's 70507",
      description:
          "Jaket denim Levi's seri 70507 dengan potongan boxy khas 90an. "
          'Denim tebal sudah melunak, semua kancing lengkap, tanpa sobek atau tambalan.',
      price: 385000,
      originalPrice: 950000,
      imageUrl:
          'https://images.unsplash.com/photo-1551537482-f2075a1d41f2?auto=format&fit=crop&w=800&q=80',
      aspectRatio: 1.0,
      category: 'Outerwear',
      condition: 'Bagus',
      size: 'L',
      stock: 1,
      createdAt: DateTime.utc(2026, 12, 20, 8),
    ),
    item(
      id: 'p2',
      title: 'Kemeja Chambray 90an',
      description:
          'Kemeja chambray biru muda dengan potongan santai khas 90an. '
          'Bahan adem, warna belum pudar, cocok dipakai tunggal atau dilapis.',
      price: 165000,
      originalPrice: 450000,
      imageUrl:
          'https://images.unsplash.com/photo-1596755094514-f87e34085b2c?auto=format&fit=crop&w=800&q=80',
      aspectRatio: 1.05,
      category: 'Atasan',
      condition: 'Like New',
      size: 'M',
      stock: 1,
      createdAt: DateTime.utc(2026, 12, 21, 8),
    ),
    item(
      id: 'p3',
      title: 'Sweater Rajut Klasik Oat',
      description:
          'Sweater rajut krem dengan detail rumbai di bagian bawah. '
          'Rajutan tebal dan lembut, tidak ada benang yang tertarik, nyaman untuk cuaca sejuk.',
      price: 175000,
      originalPrice: 480000,
      imageUrl:
          'https://images.unsplash.com/photo-1434389677669-e08b4cac3105?auto=format&fit=crop&w=800&q=80',
      aspectRatio: 0.9,
      category: 'Atasan',
      condition: 'Like New',
      size: 'All Size',
      stock: 2,
      createdAt: DateTime.utc(2026, 12, 22, 8),
    ),
    item(
      id: 'p4',
      title: 'Celana Jeans Hitam 501',
      description:
          'Celana jeans hitam potongan lurus dengan ukuran pinggang 32. '
          'Jahitan kuat, warna masih pekat, ada tanda pemakaian wajar di bagian bawah.',
      price: 210000,
      originalPrice: 550000,
      imageUrl:
          'https://images.unsplash.com/photo-1624378439575-d8705ad7ae80?auto=format&fit=crop&w=800&q=80',
      aspectRatio: 1.0,
      category: 'Bawahan',
      condition: 'Minor',
      size: '32',
      stock: 1,
      createdAt: DateTime.utc(2026, 12, 23, 8),
    ),
    item(
      id: 'p5',
      title: 'Dress Bunga Midi Seventies',
      description:
          'Dress midi merah bermotif bunga dengan ikat pinggang senada. '
          'Potongan A-line, resleting belakang berfungsi baik, bahan ringan dan tidak menerawang.',
      price: 195000,
      originalPrice: 520000,
      imageUrl:
          'https://images.unsplash.com/photo-1572804013309-59a88b7e92f1?auto=format&fit=crop&w=800&q=80',
      aspectRatio: 0.8,
      category: 'Dress',
      condition: 'Like New',
      size: 'S',
      stock: 1,
      createdAt: DateTime.utc(2026, 12, 24, 8),
    ),
    item(
      id: 'p6',
      title: 'Jaket Kulit Asli 90an',
      description:
          'Jaket kulit asli warna hitam dengan lapisan dalam rapi. '
          'Kulit masih lentur, resleting dan jahitan lengkap, sudah dirawat rutin.',
      price: 420000,
      originalPrice: 1250000,
      imageUrl:
          'https://images.unsplash.com/photo-1551028719-00167b16eac5?auto=format&fit=crop&w=800&q=80',
      aspectRatio: 1.1,
      category: 'Outerwear',
      condition: 'Bagus',
      size: 'M',
      stock: 3,
      createdAt: DateTime.utc(2026, 12, 25, 8),
    ),
  ];
}
