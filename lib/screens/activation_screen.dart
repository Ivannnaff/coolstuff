import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/api_exception.dart';
import '../state/auth_provider.dart';
import '../theme/app_theme.dart';
import '../utils/validators.dart';
import '../widgets/brand_wordmark.dart';
import '../widgets/form_error_banner.dart';

class ActivationScreen extends StatefulWidget {
  const ActivationScreen({super.key});

  @override
  State<ActivationScreen> createState() => _ActivationScreenState();
}

class _ActivationScreenState extends State<ActivationScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _codeController = TextEditingController();

  Timer? _timer;
  int _cooldown = 0;
  bool _submitting = false;
  bool _resending = false;
  String? _formError;

  @override
  void initState() {
    super.initState();
    _codeController.addListener(_onCodeChanged);
    final hint = context.read<AuthProvider>().demoOtpHint;
    _beginCountdown(hint != null ? 60 : 0);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _codeController.removeListener(_onCodeChanged);
    _codeController.dispose();
    super.dispose();
  }

  void _onCodeChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void _beginCountdown(int seconds) {
    _timer?.cancel();
    _cooldown = seconds;
    if (seconds <= 0) {
      return;
    }
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() => _cooldown = _cooldown > 0 ? _cooldown - 1 : 0);
      if (_cooldown <= 0) {
        timer.cancel();
      }
    });
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _formError = null);
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    setState(() => _submitting = true);
    try {
      await context.read<AuthProvider>().verifyOtp(_codeController.text);
      // AuthGate swaps to the seller shell once activation succeeds.
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _formError = error.message);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _formError = 'Tidak bisa terhubung. Periksa koneksi lalu coba lagi.');
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  Future<void> _resend() async {
    setState(() {
      _resending = true;
      _formError = null;
    });
    final auth = context.read<AuthProvider>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      await auth.resendOtp();
      if (!mounted) {
        return;
      }
      setState(() => _beginCountdown(60));
      messenger.showSnackBar(const SnackBar(content: Text('Kode OTP baru sudah dikirim.')));
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      final retryAfter = error.retryAfterSeconds;
      if (error.code == 'OTP_COOLDOWN' && retryAfter != null) {
        setState(() => _beginCountdown(retryAfter));
      } else {
        setState(() => _formError = error.message);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _formError = 'Tidak bisa terhubung. Periksa koneksi lalu coba lagi.');
      }
    } finally {
      if (mounted) {
        setState(() => _resending = false);
      }
    }
  }

  Future<void> _logout() async {
    final auth = context.read<AuthProvider>();
    await auth.logout();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final auth = context.watch<AuthProvider>();
    final user = auth.user;
    if (user == null) {
      return const Scaffold(body: SizedBox.shrink());
    }
    final demoCode = auth.demoOtpHint;
    final busy = _submitting || _resending;

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth <= 0 || constraints.maxHeight <= 0) {
              return const SizedBox.shrink();
            }
            return SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 36),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const BrandWordmark(fontSize: 26),
                          const Spacer(),
                          TextButton(
                            onPressed: busy ? null : _logout,
                            style: TextButton.styleFrom(foregroundColor: AppColors.muted),
                            child: const Text('Keluar'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 32),
                      Text(
                        'Aktivasi penjual.',
                        style: textTheme.displaySmall?.copyWith(fontSize: 32),
                      ),
                      const SizedBox(height: 10),
                      Text.rich(
                        TextSpan(
                          children: [
                            const TextSpan(text: 'Masukkan 6 digit kode yang dikirim ke '),
                            TextSpan(
                              text: user.email,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink,
                              ),
                            ),
                            const TextSpan(text: '. Kode berlaku 10 menit.'),
                          ],
                        ),
                        style: textTheme.bodyMedium?.copyWith(color: AppColors.muted, height: 1.55),
                      ),
                      const SizedBox(height: 20),
                      if (demoCode != null)
                        _DemoOtpCard(code: demoCode)
                      else
                        const FormInfoBox(
                          message:
                              'Kode OTP belum dikirim atau sudah tidak berlaku. Minta kode baru lewat tombol di bawah.',
                        ),
                      const SizedBox(height: 20),
                      if (_formError != null) ...[
                        FormErrorBanner(message: _formError!),
                        const SizedBox(height: 14),
                      ],
                      Form(
                        key: _formKey,
                        child: TextFormField(
                          key: const ValueKey('otp-code'),
                          controller: _codeController,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.done,
                          autofillHints: const [AutofillHints.oneTimeCode],
                          maxLength: 6,
                          buildCounter: (
                            context, {
                            required int currentLength,
                            required bool isFocused,
                            required int? maxLength,
                          }) =>
                              null,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(6),
                          ],
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontFamily: 'PlusJakartaSans',
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 10,
                            color: AppColors.ink,
                          ),
                          onFieldSubmitted: (_) {
                            if (!busy) {
                              _submit();
                            }
                          },
                          decoration: const InputDecoration(
                            labelText: 'Kode OTP',
                            hintText: '6 digit',
                            prefixIcon: Icon(Icons.pin_outlined, size: 20),
                          ),
                          validator: validateOtpCode,
                        ),
                      ),
                      const SizedBox(height: 18),
                      FilledButton(
                        key: const ValueKey('otp-submit'),
                        onPressed: busy ? null : _submit,
                        child: _submitting
                            ? const ButtonLoadingIndicator()
                            : const Text('Verifikasi'),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            _cooldown > 0
                                ? 'Kirim ulang dalam $_cooldown dtk'
                                : 'Belum menerima kode?',
                            style: const TextStyle(
                              fontFamily: 'PlusJakartaSans',
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: AppColors.muted,
                            ),
                          ),
                          if (_cooldown == 0)
                            TextButton(
                              onPressed: busy ? null : _resend,
                              child: Text(_resending ? 'Mengirim...' : 'Kirim kode OTP'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const FormInfoBox(
                        icon: Icons.shield_outlined,
                        message:
                            'Kode hangus setelah 5 kali salah. Jika kode dikirim lewat email, periksa juga folder spam.',
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _DemoOtpCard extends StatelessWidget {
  const _DemoOtpCard({required this.code});

  final String code;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: AppColors.accentSoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.key_rounded, size: 16, color: AppColors.accentDeep),
              const SizedBox(width: 6),
              const Text(
                'Kode OTP mode demo',
                style: TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.accentDeep,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            code,
            style: const TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 30,
              height: 1.15,
              fontWeight: FontWeight.w800,
              letterSpacing: 5,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Di backend asli, kode ini dikirim ke email atau tercetak di console server.',
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 12,
              height: 1.45,
              color: AppColors.muted,
            ),
          ),
        ],
      ),
    );
  }
}
