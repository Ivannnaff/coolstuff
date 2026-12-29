import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Buyer-side wishlist kept in app state, scoped per signed-in user and
/// persisted locally. It never calls the backend.
class WishlistProvider extends ChangeNotifier {
  String? _userId;
  int _token = 0;
  Set<String> _ids = <String>{};

  int get count => _ids.length;

  Set<String> get ids => Set<String>.unmodifiable(_ids);

  bool contains(String itemId) => _ids.contains(itemId);

  static String _keyFor(String userId) => 'coolstuff_wishlist_$userId';

  void updateUser(String? userId) {
    if (userId == _userId) {
      return;
    }
    _userId = userId;
    _token++;
    _ids = <String>{};
    if (userId != null) {
      final token = _token;
      Future<void>.microtask(() => _load(userId, token));
    }
  }

  Future<void> _load(String userId, int token) async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getStringList(_keyFor(userId)) ?? const <String>[];
    if (token != _token) {
      return;
    }
    _ids = stored.toSet();
    notifyListeners();
  }

  /// Returns true when the item was added, false when it was removed.
  bool toggle(String itemId) {
    final added = !_ids.contains(itemId);
    final next = Set<String>.of(_ids);
    if (added) {
      next.add(itemId);
    } else {
      next.remove(itemId);
    }
    _ids = next;
    notifyListeners();
    final userId = _userId;
    if (userId != null) {
      unawaited(_persist(userId, next));
    }
    return added;
  }

  Future<void> _persist(String userId, Set<String> ids) async {
    final prefs = await SharedPreferences.getInstance();
    final sorted = ids.toList()..sort();
    await prefs.setStringList(_keyFor(userId), sorted);
  }
}
