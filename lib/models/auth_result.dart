import 'app_user.dart';

class AuthResult {
  const AuthResult({required this.token, required this.user, this.otpSent = false});

  final String token;
  final AppUser user;
  final bool otpSent;
}
