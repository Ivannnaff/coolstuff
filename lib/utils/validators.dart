final RegExp _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

String? validateName(String? value) {
  final name = (value ?? '').trim();
  if (name.isEmpty) {
    return 'Nama wajib diisi';
  }
  if (name.length < 2) {
    return 'Nama minimal 2 karakter';
  }
  if (name.length > 60) {
    return 'Nama maksimal 60 karakter';
  }
  return null;
}

String? validateEmail(String? value) {
  final email = (value ?? '').trim();
  if (email.isEmpty) {
    return 'Email wajib diisi';
  }
  if (!_emailPattern.hasMatch(email)) {
    return 'Format email belum benar';
  }
  return null;
}

String? validateNewPassword(String? value) {
  final password = value ?? '';
  if (password.isEmpty) {
    return 'Password wajib diisi';
  }
  if (password.length < 8) {
    return 'Password minimal 8 karakter';
  }
  if (password.length > 72) {
    return 'Password maksimal 72 karakter';
  }
  return null;
}

String? validateLoginPassword(String? value) {
  if ((value ?? '').isEmpty) {
    return 'Password wajib diisi';
  }
  return null;
}

String? validateOtpCode(String? value) {
  final code = (value ?? '').trim();
  if (code.isEmpty) {
    return 'Kode OTP wajib diisi';
  }
  if (!RegExp(r'^\d{6}$').hasMatch(code)) {
    return 'Kode OTP harus 6 digit angka';
  }
  return null;
}
