enum UserRole {
  buyer,
  seller;

  static UserRole fromWire(String value) =>
      value == 'seller' ? UserRole.seller : UserRole.buyer;

  String get wire => name;

  String get label => this == UserRole.seller ? 'Penjual' : 'Pembeli';

  bool get isSeller => this == UserRole.seller;

  bool get isBuyer => this == UserRole.buyer;
}

class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.isActivated,
    required this.createdAt,
  });

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      id: json['id'] as String,
      name: json['name'] as String,
      email: json['email'] as String,
      role: UserRole.fromWire(json['role'] as String),
      isActivated: json['isActivated'] as bool? ?? false,
      createdAt: DateTime.parse(json['createdAt'] as String).toUtc(),
    );
  }

  final String id;
  final String name;
  final String email;
  final UserRole role;
  final bool isActivated;
  final DateTime createdAt;

  bool get isActiveSeller => role.isSeller && isActivated;

  String get initials {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) {
      return '?';
    }
    final first = parts.first.substring(0, 1);
    final second = parts.length > 1 ? parts[1].substring(0, 1) : '';
    return (first + second).toUpperCase();
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'role': role.wire,
      'isActivated': isActivated,
      'createdAt': createdAt.toUtc().toIso8601String(),
    };
  }

  AppUser copyWith({bool? isActivated}) {
    return AppUser(
      id: id,
      name: name,
      email: email,
      role: role,
      isActivated: isActivated ?? this.isActivated,
      createdAt: createdAt,
    );
  }
}
