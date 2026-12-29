import '../models/app_user.dart';
import '../models/auth_result.dart';
import '../models/chat_message.dart';
import '../models/conversation.dart';
import '../models/thrift_item.dart';
import 'chat_event.dart';

/// Single seam between the UI and the backend contract in docs/API_BACKEND.md.
/// MockRepository implements it for UI work; ApiRepository will implement the
/// same methods over REST and WebSocket without touching screens or providers.
abstract class AppRepository {
  Future<AppUser?> restoreSession();

  Future<AuthResult> login({required String email, required String password});

  Future<AuthResult> register({
    required String name,
    required String email,
    required String password,
    required UserRole role,
  });

  Future<void> resendOtp(String email);

  Future<AuthResult> verifyOtp({required String email, required String code});

  Future<void> logout();

  Future<List<String>> fetchCategories();

  Future<List<ThriftItem>> fetchProducts({
    String? search,
    String? category,
    String? condition,
    String? sellerId,
  });

  Future<ThriftItem> fetchProduct(String id);

  Future<ThriftItem> createProduct(ProductDraft draft);

  Future<ThriftItem> updateProduct(String id, ProductDraft draft);

  Future<void> deleteProduct(String id);

  Future<List<Conversation>> fetchConversations();

  Future<Conversation> openConversation(String productId);

  Future<List<ChatMessage>> fetchMessages(String conversationId);

  Future<void> markConversationRead(String conversationId);

  Future<void> deleteConversation(String conversationId);

  Future<void> deleteMessage(String conversationId, String messageId);

  Stream<ChatEvent> get events;

  Future<void> connectRealtime();

  Future<void> disconnectRealtime();

  /// Enqueues a message and returns the `tempId` used to match `message:ack`.
  String sendMessage({required String conversationId, required String text});

  void sendTyping({required String conversationId, required bool isTyping});
}
