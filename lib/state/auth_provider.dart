import 'package:flutter/foundation.dart';

import '../config.dart';
import '../models/api_exception.dart';
import '../models/app_user.dart';
import '../repositories/app_repository.dart';
import '../repositories/mock_repository.dart';

enum AuthStatus { restoring, signedOut, signedIn }

class AuthProvider extends ChangeNotifier {
  AuthProvider(this._repository);

  final AppRepository _repository;

  AuthStatus _status = AuthStatus.restoring;
  AppUser? _user;
  bool _busy = false;
  String? _demoOtpHint;

  AuthStatus get status => _status;

  AppUser? get user => _user;

  bool get busy => _busy;

  /// Mock-only OTP code shown on the activation screen; null against a real
  /// backend because the code is never returned by the API.
  String? get demoOtpHint => _demoOtpHint;

  Future<void> restoreSession() async {
    try {
      final restored = await _repository.restoreSession();
      _user = restored;
      _status = restored == null ? AuthStatus.signedOut : AuthStatus.signedIn;
    } catch (_) {
      _user = null;
      _status = AuthStatus.signedOut;
    }
    notifyListeners();
  }

  Future<void> login({required String email, required String password}) async {
    await _run(() async {
      final result = await _repository.login(email: email.trim(), password: password);
      _user = result.user;
      _demoOtpHint = null;
      _status = AuthStatus.signedIn;
    });
  }

  Future<void> register({
    required String name,
    required String email,
    required String password,
    required UserRole role,
  }) async {
    await _run(() async {
      final result = await _repository.register(
        name: name.trim(),
        email: email.trim(),
        password: password,
        role: role,
      );
      _user = result.user;
      _demoOtpHint = kUseMock && result.otpSent ? kDemoOtpCode : null;
      _status = AuthStatus.signedIn;
    });
  }

  Future<void> verifyOtp(String code) async {
    final current = _user;
    if (current == null) {
      throw const ApiException('UNAUTHORIZED', 'Sesi berakhir. Silakan masuk lagi.');
    }
    await _run(() async {
      try {
        final result = await _repository.verifyOtp(email: current.email, code: code.trim());
        _user = result.user;
        _demoOtpHint = null;
      } on ApiException catch (error) {
        if (error.code == 'OTP_EXPIRED' ||
            error.code == 'TOO_MANY_ATTEMPTS' ||
            error.code == 'NOT_FOUND' ||
            error.code == 'ALREADY_ACTIVATED') {
          _demoOtpHint = null;
        }
        rethrow;
      }
    });
  }

  Future<void> resendOtp() async {
    final current = _user;
    if (current == null) {
      throw const ApiException('UNAUTHORIZED', 'Sesi berakhir. Silakan masuk lagi.');
    }
    await _run(() async {
      await _repository.resendOtp(current.email);
      if (kUseMock) {
        _demoOtpHint = kDemoOtpCode;
      }
    });
  }

  Future<void> logout() async {
    try {
      await _repository.logout();
    } catch (_) {
      // Local session is cleared regardless of network state.
    }
    _user = null;
    _demoOtpHint = null;
    _status = AuthStatus.signedOut;
    notifyListeners();
  }

  /// Restores the seeded demo data on the mock backend, then signs out.
  Future<void> resetDemoData() async {
    final repository = _repository;
    if (repository is MockRepository) {
      await repository.resetDemoData();
    }
    _user = null;
    _demoOtpHint = null;
    _status = AuthStatus.signedOut;
    notifyListeners();
  }

  Future<void> _run(Future<void> Function() action) async {
    _busy = true;
    notifyListeners();
    try {
      await action();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }
}
