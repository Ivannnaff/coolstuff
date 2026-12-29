import '../utils/formatters.dart' as fmt;

const List<String> kCategories = [
  'Outerwear',
  'Atasan',
  'Sepatu',
  'Tas',
  'Elektronik',
  'Aksesoris',
  'Lainnya',
];

const List<String> kConditions = ['Like New', 'Bagus', 'Minor'];

const double kMinAspectRatio = 0.75;
const double kMaxAspectRatio = 1.3;

class ThriftItem {
  const ThriftItem({
    required this.id,
    required this.title,
    required this.description,
    required this.price,
    required this.originalPrice,
    required this.imageUrl,
    required this.imageAspectRatio,
    required this.category,
    required this.condition,
    required this.size,
    required this.stock,
    required this.sellerId,
    required this.sellerName,
    required this.createdAt,
    required this.updatedAt,
  });

  factory ThriftItem.fromJson(Map<String, dynamic> json) {
    return ThriftItem(
      id: json['id'] as String,
      title: json['title'] as String,
      description: json['description'] as String,
      price: (json['price'] as num).toInt(),
      originalPrice: (json['originalPrice'] as num).toInt(),
      imageUrl: json['imageUrl'] as String,
      imageAspectRatio: (json['imageAspectRatio'] as num).toDouble(),
      category: json['category'] as String,
      condition: json['condition'] as String,
      size: json['size'] as String,
      stock: (json['stock'] as num).toInt(),
      sellerId: json['sellerId'] as String,
      sellerName: json['sellerName'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String).toUtc(),
      updatedAt: DateTime.parse(json['updatedAt'] as String).toUtc(),
    );
  }

  final String id;
  final String title;
  final String description;
  final int price;
  final int originalPrice;
  final String imageUrl;
  final double imageAspectRatio;
  final String category;
  final String condition;
  final String size;
  final int stock;
  final String sellerId;
  final String sellerName;
  final DateTime createdAt;
  final DateTime updatedAt;

  String get formattedPrice => fmt.formatRupiah(price);

  String get formattedOriginalPrice => fmt.formatRupiah(originalPrice);

  int get discountPercent => fmt.discountPercent(price, originalPrice);

  double get safeAspectRatio =>
      imageAspectRatio.clamp(kMinAspectRatio, kMaxAspectRatio).toDouble();

  String get sizeLabel => size == 'All Size' ? 'All Size' : 'Ukuran $size';

  String get conditionAndSize => '$condition · $sizeLabel';

  bool get inStock => stock > 0;

  ThriftItem copyWith({
    String? title,
    String? description,
    int? price,
    int? originalPrice,
    String? imageUrl,
    double? imageAspectRatio,
    String? category,
    String? condition,
    String? size,
    int? stock,
    DateTime? updatedAt,
  }) {
    return ThriftItem(
      id: id,
      title: title ?? this.title,
      description: description ?? this.description,
      price: price ?? this.price,
      originalPrice: originalPrice ?? this.originalPrice,
      imageUrl: imageUrl ?? this.imageUrl,
      imageAspectRatio: imageAspectRatio ?? this.imageAspectRatio,
      category: category ?? this.category,
      condition: condition ?? this.condition,
      size: size ?? this.size,
      stock: stock ?? this.stock,
      sellerId: sellerId,
      sellerName: sellerName,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'price': price,
      'originalPrice': originalPrice,
      'imageUrl': imageUrl,
      'imageAspectRatio': imageAspectRatio,
      'category': category,
      'condition': condition,
      'size': size,
      'stock': stock,
      'sellerId': sellerId,
      'sellerName': sellerName,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }
}

/// Editable product fields sent to POST /products and PUT /products/:id.
/// Read-only fields (id, sellerId, sellerName, timestamps) are never sent.
class ProductDraft {
  const ProductDraft({
    required this.title,
    required this.description,
    required this.price,
    required this.originalPrice,
    required this.imageUrl,
    required this.imageAspectRatio,
    required this.category,
    required this.condition,
    required this.size,
    required this.stock,
  });

  factory ProductDraft.fromItem(ThriftItem item) {
    return ProductDraft(
      title: item.title,
      description: item.description,
      price: item.price,
      originalPrice: item.originalPrice,
      imageUrl: item.imageUrl,
      imageAspectRatio: item.imageAspectRatio,
      category: item.category,
      condition: item.condition,
      size: item.size,
      stock: item.stock,
    );
  }

  final String title;
  final String description;
  final int price;
  final int originalPrice;
  final String imageUrl;
  final double imageAspectRatio;
  final String category;
  final String condition;
  final String size;
  final int stock;

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'description': description,
      'price': price,
      'originalPrice': originalPrice,
      'imageUrl': imageUrl,
      'imageAspectRatio': imageAspectRatio,
      'category': category,
      'condition': condition,
      'size': size,
      'stock': stock,
    };
  }
}
