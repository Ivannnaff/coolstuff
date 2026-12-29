import '../models/chat_message.dart';

/// Events delivered by the realtime channel (docs/API_BACKEND.md section 8).
sealed class ChatEvent {
  const ChatEvent();
}

class RealtimeConnectedEvent extends ChatEvent {
  const RealtimeConnectedEvent();
}

class RealtimeDisconnectedEvent extends ChatEvent {
  const RealtimeDisconnectedEvent();
}

class PresenceInitEvent extends ChatEvent {
  const PresenceInitEvent(this.onlineUserIds);

  final Set<String> onlineUserIds;
}

class PresenceEvent extends ChatEvent {
  const PresenceEvent({required this.userId, required this.isOnline});

  final String userId;
  final bool isOnline;
}

class MessageAckEvent extends ChatEvent {
  const MessageAckEvent({required this.tempId, required this.message});

  final String tempId;
  final ChatMessage message;
}

class MessageNewEvent extends ChatEvent {
  const MessageNewEvent(this.message);

  final ChatMessage message;
}

class MessageReadEvent extends ChatEvent {
  const MessageReadEvent({
    required this.conversationId,
    required this.readerId,
    required this.upToMessageId,
  });

  final String conversationId;
  final String readerId;
  final String? upToMessageId;
}

class MessageDeletedEvent extends ChatEvent {
  const MessageDeletedEvent({required this.conversationId, required this.messageId});

  final String conversationId;
  final String messageId;
}

class ConversationDeletedEvent extends ChatEvent {
  const ConversationDeletedEvent(this.conversationId);

  final String conversationId;
}

class TypingEvent extends ChatEvent {
  const TypingEvent({
    required this.conversationId,
    required this.userId,
    required this.isTyping,
  });

  final String conversationId;
  final String userId;
  final bool isTyping;
}

class ChatErrorEvent extends ChatEvent {
  const ChatErrorEvent({
    required this.code,
    required this.message,
    this.requestType,
    this.tempId,
  });

  final String code;
  final String message;
  final String? requestType;
  final String? tempId;
}
