/// Error envelope from docs/API_BACKEND.md section 2.
class ApiException implements Exception {
  const ApiException(
    this.code,
    this.message, {
    this.fieldErrors = const {},
    this.retryAfterSeconds,
  });

  final String code;
  final String message;
  final Map<String, String> fieldErrors;
  final int? retryAfterSeconds;

  bool get isUnauthorized => code == 'UNAUTHORIZED';

  @override
  String toString() => message;
}
