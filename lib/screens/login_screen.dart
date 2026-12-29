import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../models/api_exception.dart';
import '../state/auth_provider.dart';
import '../theme/app_theme.dart';
import '../utils/validators.dart';
import '../widgets/brand_wordmark.dart';
import '../widgets/form_error_banner.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _submitting = false;
  String? _formError;
  Map<String, String> _serverErrors = const {};

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _clearServerError(String field) {
    if (_serverErrors.containsKey(field)) {
      setState(() {
        _serverErrors = Map<String, String>.of(_serverErrors)..remove(field);
      });
    }
  }

  void _fillDemoAccount(String email) {
    FocusScope.of(context).unfocus();
    _emailController.text = email;
    _passwordController.text = kDemoPassword;
    setState(() {
      _formError = null;
      _serverErrors = const {};
    });
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _formError = null;
      _serverErrors = const {};
    });
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    setState(() => _submitting = true);
    try {
      await context.read<AuthProvider>().login(
        email: _emailController.text,
        password: _passwordController.text,
      );
      // AuthGate swaps the root screen once the session changes.
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _formError = error.fieldErrors.isEmpty ? error.message : null;
        _serverErrors = error.fieldErrors;
      });
      _formKey.currentState?.validate();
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

  void _openRegister() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const RegisterScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth <= 0 || constraints.maxHeight <= 0) {
              return const SizedBox.shrink();
            }
            return SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 16),
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: BrandWordmark(fontSize: 46),
                        ),
                        const SizedBox(height: 40),
                        Text('Masuk', style: textTheme.headlineMedium),
                        const SizedBox(height: 6),
                        Text(
                          'Gunakan email dan password akun coolstuff kamu.',
                          style: textTheme.bodySmall?.copyWith(fontSize: 13.5, height: 1.5),
                        ),
                        const SizedBox(height: 24),
                        if (_formError != null) ...[
                          FormErrorBanner(message: _formError!),
                          const SizedBox(height: 16),
                        ],
                        TextFormField(
                          key: const ValueKey('login-email'),
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          autocorrect: false,
                          enableSuggestions: false,
                          autofillHints: const [AutofillHints.email],
                          onChanged: (_) => _clearServerError('email'),
                          decoration: const InputDecoration(
                            labelText: 'Email',
                            hintText: 'nama@email.com',
                            prefixIcon: Icon(Icons.alternate_email_rounded, size: 20),
                          ),
                          validator: (value) =>
                              validateEmail(value) ?? _serverErrors['email'],
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          key: const ValueKey('login-password'),
                          controller: _passwordController,
                          obscureText: _obscurePassword,
                          textInputAction: TextInputAction.done,
                          autofillHints: const [AutofillHints.password],
                          onFieldSubmitted: (_) {
                            if (!_submitting) {
                              _submit();
                            }
                          },
                          onChanged: (_) => _clearServerError('password'),
                          decoration: InputDecoration(
                            labelText: 'Password',
                            prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
                            suffixIcon: IconButton(
                              tooltip: _obscurePassword
                                  ? 'Tampilkan password'
                                  : 'Sembunyikan password',
                              onPressed: () {
                                setState(() => _obscurePassword = !_obscurePassword);
                              },
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                                size: 20,
                              ),
                            ),
                          ),
                          validator: (value) =>
                              validateLoginPassword(value) ?? _serverErrors['password'],
                        ),
                        const SizedBox(height: 22),
                        FilledButton(
                          key: const ValueKey('login-submit'),
                          onPressed: _submitting ? null : _submit,
                          child: _submitting
                              ? const ButtonLoadingIndicator()
                              : const Text('Masuk'),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'Belum punya akun?',
                              style: textTheme.bodySmall?.copyWith(fontSize: 13.5),
                            ),
                            TextButton(
                              onPressed: _submitting ? null : _openRegister,
                              child: const Text('Daftar'),
                            ),
                          ],
                        ),
                        if (kUseMock) ...[
                          const SizedBox(height: 24),
                          _DemoAccountsPanel(onSelect: _fillDemoAccount),
                        ],
                      ],
                    ),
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

class _DemoAccountsPanel extends StatelessWidget {
  const _DemoAccountsPanel({required this.onSelect});

  final ValueChanged<String> onSelect;

  static const List<({String label, String email})> _accounts = [
    (label: 'Pembeli', email: 'pembeli@coolstuff.com'),
    (label: 'Penjual aktif', email: 'penjual@coolstuff.com'),
    (label: 'Penjual belum aktif', email: 'calon@coolstuff.com'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
      decoration: BoxDecoration(
        color: AppColors.fill,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Row(
              children: [
                const Text(
                  'Akun demo',
                  style: TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'Mode mock',
                    style: TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.muted,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Text(
              'Ketuk salah satu untuk mengisi form. Password semua akun: $kDemoPassword',
              style: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 12.5,
                height: 1.45,
                color: AppColors.muted,
              ),
            ),
          ),
          const SizedBox(height: 6),
          for (final account in _accounts)
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => onSelect(account.email),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 46),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              account.label,
                              style: const TextStyle(
                                fontFamily: 'PlusJakartaSans',
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              account.email,
                              style: const TextStyle(
                                fontFamily: 'PlusJakartaSans',
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.only(right: 6),
                        child: Icon(
                          Icons.arrow_outward_rounded,
                          size: 16,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
