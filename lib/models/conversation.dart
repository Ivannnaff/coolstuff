import '../utils/formatters.dart' as fmt;

class ProductSummary {
  const ProductSummary({
    required this.id,
    required this.title,
    required this.price,
    required this.imageUrl,
    required this.imageAspectRatio,
    required this.stock,
  });

  factory ProductSummary.fromJson(Map<String, dynamic> json) {
    return ProductSummary(
      id: json['id'] as String,
      title: json['title'] as String,
      price: (json['price'] as num).toInt(),
      imageUrl: json['imageUrl'] as String,
      imageAspectRatio: (json['imageAspectRatio'] as num).toDouble(),
      stock: (json['stock'] as num).toInt(),
    );
  }

  final String id;
  final String title;
  final int price;
  final String imageUrl;
  final double imageAspectRatio;
  final int stock;

  String get formattedPrice => fmt.formatRupiah(price);

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'price': price,
      'imageUrl': imageUrl,
      'imageAspectRatio': imageAspectRatio,
      'stock': stock,
    };
  }
}

class ChatParticipant {
  const ChatParticipant({required this.id, required this.name});

  factory ChatParticipant.fromJson(Map<String, dynamic> json) {
    return ChatParticipant(id: json['id'] as String, name: json['name'] as String);
  }

  final String id;
  final String name;

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((part) => part.isNotEmpty).toList();
    if (parts.isEmpty) {
      return '?';
    }
    final first = parts.first.substring(0, 1);
    final second = parts.length > 1 ? parts[1].substring(0, 1) : '';
    return (first + second).toUpperCase();
  }

  Map<String, dynamic> toJson() => {'id': id, 'name': name};
}

class Conversation {
  const Conversation({
    required this.id,
    required this.product,
    required this.buyer,
    required this.seller,
    required this.lastMessage,
    required this.lastMessageAt,
    required this.unread,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Conversation.fromJson(Map<String, dynamic> json) {
    final lastMessageAt = json['lastMessageAt'] as String?;
    return Conversation(
      id: json['id'] as String,
      product: ProductSummary.fromJson(json['product'] as Map<String, dynamic>),
      buyer: ChatParticipant.fromJson(json['buyer'] as Map<String, dynamic>),
      seller: ChatParticipant.fromJson(json['seller'] as Map<String, dynamic>),
      lastMessage: json['lastMessage'] as String?,
      lastMessageAt: lastMessageAt == null ? null : DateTime.parse(lastMessageAt).toUtc(),
      unread: (json['unread'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.parse(json['createdAt'] as String).toUtc(),
      updatedAt: DateTime.parse(json['updatedAt'] as String).toUtc(),
    );
  }

  final String id;
  final ProductSummary product;
  final ChatParticipant buyer;
  final ChatParticipant seller;
  final String? lastMessage;
  final DateTime? lastMessageAt;
  final int unread;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Latest activity used to sort the conversation list.
  DateTime get activityAt => lastMessageAt ?? createdAt;

  ChatParticipant counterpartFor(String userId) => userId == buyer.id ? seller : buyer;

  bool hasParticipant(String userId) => userId == buyer.id || userId == seller.id;

  Conversation withPreview(String? message, DateTime? at, {DateTime? updatedAt}) {
    return Conversation(
      id: id,
      product: product,
      buyer: buyer,
      seller: seller,
      lastMessage: message,
      lastMessageAt: at,
      unread: unread,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Conversation withUnread(int value) {
    return Conversation(
      id: id,
      product: product,
      buyer: buyer,
      seller: seller,
      lastMessage: lastMessage,
      lastMessageAt: lastMessageAt,
      unread: value,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  Conversation withProduct(ProductSummary value) {
    return Conversation(
      id: id,
      product: value,
      buyer: buyer,
      seller: seller,
      lastMessage: lastMessage,
      lastMessageAt: lastMessageAt,
      unread: unread,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'product': product.toJson(),
      'buyer': buyer.toJson(),
      'seller': seller.toJson(),
      'lastMessage': lastMessage,
      'lastMessageAt': lastMessageAt?.toUtc().toIso8601String(),
      'unread': unread,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }
}
