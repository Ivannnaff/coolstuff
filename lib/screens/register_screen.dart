import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/api_exception.dart';
import '../models/app_user.dart';
import '../state/auth_provider.dart';
import '../theme/app_theme.dart';
import '../utils/validators.dart';
import '../widgets/form_error_banner.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final GlobalKey<FormFieldState<String>> _confirmFieldKey = GlobalKey<FormFieldState<String>>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();

  UserRole _role = UserRole.buyer;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _submitting = false;
  String? _formError;
  Map<String, String> _serverErrors = const {};

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _clearServerError(String field) {
    if (_serverErrors.containsKey(field)) {
      setState(() {
        _serverErrors = Map<String, String>.of(_serverErrors)..remove(field);
      });
    }
  }

  String? _validateConfirm(String? value) {
    final confirm = value ?? '';
    if (confirm.isEmpty) {
      return 'Ulangi password wajib diisi';
    }
    if (confirm != _passwordController.text) {
      return 'Password belum sama';
    }
    return null;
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
      final auth = context.read<AuthProvider>();
      final navigator = Navigator.of(context);
      final messenger = ScaffoldMessenger.of(context);
      await auth.register(
        name: _nameController.text,
        email: _emailController.text,
        password: _passwordController.text,
        role: _role,
      );
      if (!mounted) {
        return;
      }
      navigator.popUntil((route) => route.isFirst);
      if (_role == UserRole.buyer) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Akun pembeli dibuat. Selamat datang di coolstuff.')),
        );
      }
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

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth <= 0 || constraints.maxHeight <= 0) {
              return const SizedBox.shrink();
            }
            return SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 36),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Buat akun.',
                          style: textTheme.displaySmall?.copyWith(fontSize: 32),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Pilih jenis akun lalu isi data diri kamu.',
                          style: textTheme.bodySmall?.copyWith(fontSize: 13.5, height: 1.5),
                        ),
                        const SizedBox(height: 22),
                        const Text(
                          'Daftar sebagai',
                          style: TextStyle(
                            fontFamily: 'PlusJakartaSans',
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                        const SizedBox(height: 10),
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: _RoleCard(
                                  key: const ValueKey('role-buyer'),
                                  title: 'Pembeli',
                                  description: 'Belanja, simpan wishlist, dan chat penjual.',
                                  icon: Icons.shopping_bag_outlined,
                                  selected: _role == UserRole.buyer,
                                  onTap: () => setState(() => _role = UserRole.buyer),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _RoleCard(
                                  key: const ValueKey('role-seller'),
                                  title: 'Penjual',
                                  description: 'Buka lapak dan kelola barang setelah aktivasi OTP.',
                                  icon: Icons.storefront_outlined,
                                  selected: _role == UserRole.seller,
                                  onTap: () => setState(() => _role = UserRole.seller),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (_role.isSeller) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: AppColors.accentSoft,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: EdgeInsets.only(top: 1),
                                  child: Icon(
                                    Icons.info_outline_rounded,
                                    size: 18,
                                    color: AppColors.accentDeep,
                                  ),
                                ),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Akun penjual perlu aktivasi dengan kode OTP 6 digit sebelum bisa menambah barang.',
                                    style: TextStyle(
                                      fontFamily: 'PlusJakartaSans',
                                      fontSize: 12.5,
                                      height: 1.45,
                                      fontWeight: FontWeight.w500,
                                      color: AppColors.accentDeep,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 22),
                        if (_formError != null) ...[
                          FormErrorBanner(message: _formError!),
                          const SizedBox(height: 16),
                        ],
                        TextFormField(
                          key: const ValueKey('register-name'),
                          controller: _nameController,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.name],
                          inputFormatters: [LengthLimitingTextInputFormatter(60)],
                          onChanged: (_) => _clearServerError('name'),
                          decoration: const InputDecoration(
                            labelText: 'Nama lengkap',
                            hintText: 'Nama yang tampil di akun',
                            prefixIcon: Icon(Icons.person_outline_rounded, size: 20),
                          ),
                          validator: (value) => validateName(value) ?? _serverErrors['name'],
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          key: const ValueKey('register-email'),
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
                          validator: (value) => validateEmail(value) ?? _serverErrors['email'],
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          key: const ValueKey('register-password'),
                          controller: _passwordController,
                          obscureText: _obscurePassword,
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.newPassword],
                          inputFormatters: [LengthLimitingTextInputFormatter(72)],
                          onChanged: (_) {
                            _clearServerError('password');
                            // Re-check only the confirmation field when either changes.
                            if (_confirmController.text.isNotEmpty) {
                              _confirmFieldKey.currentState?.validate();
                            }
                          },
                          decoration: InputDecoration(
                            labelText: 'Password',
                            hintText: 'Minimal 8 karakter',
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
                              validateNewPassword(value) ?? _serverErrors['password'],
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          key: _confirmFieldKey,
                          controller: _confirmController,
                          obscureText: _obscureConfirm,
                          textInputAction: TextInputAction.done,
                          autofillHints: const [AutofillHints.newPassword],
                          inputFormatters: [LengthLimitingTextInputFormatter(72)],
                          onFieldSubmitted: (_) {
                            if (!_submitting) {
                              _submit();
                            }
                          },
                          decoration: InputDecoration(
                            labelText: 'Ulangi password',
                            prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
                            suffixIcon: IconButton(
                              tooltip: _obscureConfirm
                                  ? 'Tampilkan ulangi password'
                                  : 'Sembunyikan ulangi password',
                              onPressed: () {
                                setState(() => _obscureConfirm = !_obscureConfirm);
                              },
                              icon: Icon(
                                _obscureConfirm
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                                size: 20,
                              ),
                            ),
                          ),
                          validator: _validateConfirm,
                        ),
                        const SizedBox(height: 24),
                        FilledButton(
                          key: const ValueKey('register-submit'),
                          onPressed: _submitting ? null : _submit,
                          child: _submitting
                              ? const ButtonLoadingIndicator()
                              : Text(
                                  _role.isSeller ? 'Daftar sebagai penjual' : 'Daftar sebagai pembeli',
                                ),
                        ),
                        const SizedBox(height: 8),
                        Center(
                          child: TextButton(
                            onPressed: _submitting ? null : () => Navigator.of(context).maybePop(),
                            style: TextButton.styleFrom(foregroundColor: AppColors.muted),
                            child: const Text('Sudah punya akun? Masuk'),
                          ),
                        ),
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

class _RoleCard extends StatelessWidget {
  const _RoleCard({
    super.key,
    required this.title,
    required this.description,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String description;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: 'Daftar sebagai $title',
      onTap: onTap,
      child: ExcludeSemantics(
        child: Material(
          color: selected ? AppColors.accentSoft.withValues(alpha: 0.55) : AppColors.surface,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: selected ? AppColors.ink : AppColors.line,
              width: selected ? 1.6 : 1,
            ),
          ),
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(icon, size: 22, color: AppColors.ink),
                      const Spacer(),
                      Icon(
                        selected
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        size: 20,
                        color: selected ? AppColors.accent : AppColors.lineStrong,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    title,
                    style: const TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: const TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: 12,
                      height: 1.42,
                      fontWeight: FontWeight.w400,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
