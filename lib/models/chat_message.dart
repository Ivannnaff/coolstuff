enum MessageSendState { sent, sending, failed }

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.text,
    required this.isRead,
    required this.createdAt,
    this.sendState = MessageSendState.sent,
    this.tempId,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: json['id'] as String,
      conversationId: json['conversationId'] as String,
      senderId: json['senderId'] as String,
      text: json['text'] as String,
      isRead: json['isRead'] as bool? ?? false,
      createdAt: DateTime.parse(json['createdAt'] as String).toUtc(),
    );
  }

  /// Local id while a message waits for `message:ack`; null once acknowledged.
  final String id;
  final String conversationId;
  final String senderId;
  final String text;
  final bool isRead;
  final DateTime createdAt;
  final MessageSendState sendState;
  final String? tempId;

  bool get isSending => sendState == MessageSendState.sending;

  bool get isFailed => sendState == MessageSendState.failed;

  bool get isDelivered => sendState == MessageSendState.sent;

  ChatMessage copyWith({
    String? id,
    bool? isRead,
    MessageSendState? sendState,
    String? tempId,
    bool clearTempId = false,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      conversationId: conversationId,
      senderId: senderId,
      text: text,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt,
      sendState: sendState ?? this.sendState,
      tempId: clearTempId ? null : (tempId ?? this.tempId),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'conversationId': conversationId,
      'senderId': senderId,
      'text': text,
      'isRead': isRead,
      'createdAt': createdAt.toUtc().toIso8601String(),
    };
  }
}
