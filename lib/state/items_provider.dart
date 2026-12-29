import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/api_exception.dart';
import '../models/app_user.dart';
import '../models/thrift_item.dart';
import '../repositories/app_repository.dart';

class ItemsProvider extends ChangeNotifier {
  ItemsProvider(this._repository);

  final AppRepository _repository;

  String? _userId;
  int _sessionToken = 0;
  List<ThriftItem> _items = const [];
  List<String> _categories = kCategories;
  bool _loading = false;
  bool _loaded = false;
  String? _error;

  List<ThriftItem> get items => _items;

  List<String> get categories => _categories;

  bool get isLoading => _loading;

  bool get isLoaded => _loaded;

  String? get error => _error;

  bool get hasError => _error != null;

  ThriftItem? findById(String id) {
    for (final item in _items) {
      if (item.id == id) {
        return item;
      }
    }
    return null;
  }

  List<ThriftItem> itemsBySeller(String sellerId) =>
      _items.where((item) => item.sellerId == sellerId).toList();

  /// Called from ChangeNotifierProxyProvider whenever the signed-in user
  /// changes. Fields are reset synchronously; network work starts in a
  /// microtask so listeners are never notified during build.
  void updateSession(AppUser? user) {
    final id = user?.id;
    if (id == _userId) {
      return;
    }
    _userId = id;
    _sessionToken++;
    _items = const [];
    _loading = id != null;
    _loaded = false;
    _error = null;
    if (id != null) {
      final token = _sessionToken;
      Future<void>.microtask(() => _load(token));
    }
  }

  Future<void> _load(int token, {bool keepItems = false}) async {
    if (token != _sessionToken) {
      return;
    }
    _loading = true;
    _error = null;
    if (!keepItems) {
      _items = const [];
      _loaded = false;
    }
    notifyListeners();
    try {
      final results = await Future.wait([
        _repository.fetchProducts(),
        _repository.fetchCategories(),
      ]);
      if (token != _sessionToken) {
        return;
      }
      _items = results[0] as List<ThriftItem>;
      _categories = results[1] as List<String>;
      _loaded = true;
    } on ApiException catch (error) {
      if (token == _sessionToken) {
        _error = error.message;
      }
    } catch (_) {
      if (token == _sessionToken) {
        _error = 'Tidak bisa memuat barang. Periksa koneksi lalu coba lagi.';
      }
    } finally {
      if (token == _sessionToken) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> reload() async {
    if (_userId == null) {
      return;
    }
    await _load(_sessionToken);
  }

  Future<void> refresh() async {
    if (_userId == null) {
      return;
    }
    await _load(_sessionToken, keepItems: _items.isNotEmpty);
  }

  Future<ThriftItem> createProduct(ProductDraft draft) async {
    final item = await _repository.createProduct(draft);
    _items = [item, ..._items];
    notifyListeners();
    return item;
  }

  Future<ThriftItem> updateProduct(String id, ProductDraft draft) async {
    final updated = await _repository.updateProduct(id, draft);
    _items = [
      for (final item in _items)
        if (item.id == id) updated else item,
    ];
    notifyListeners();
    return updated;
  }

  Future<void> deleteProduct(String id) async {
    await _repository.deleteProduct(id);
    _items = _items.where((item) => item.id != id).toList();
    notifyListeners();
  }
}
