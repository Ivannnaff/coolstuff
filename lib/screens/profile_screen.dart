import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../models/app_user.dart';
import '../state/auth_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/badges.dart';

/// Account screen. Used as the buyer's Profil tab (`embedded: true`) and as a
/// pushed screen from the seller's Beranda avatar.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, this.embedded = false});

  final bool embedded;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _working = false;

  Future<void> _logout() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Keluar dari akun?',
      message: 'Kamu perlu masuk lagi untuk mengakses wishlist dan chat.',
      confirmLabel: 'Keluar',
      destructive: true,
    );
    if (!confirmed || !mounted) {
      return;
    }
    setState(() => _working = true);
    final navigator = Navigator.of(context);
    final auth = context.read<AuthProvider>();
    try {
      await auth.logout();
    } finally {
      if (mounted) {
        navigator.popUntil((route) => route.isFirst);
        setState(() => _working = false);
      }
    }
  }

  Future<void> _resetDemo() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Reset data demo?',
      message:
          'Semua perubahan demo, wishlist, dan sesi yang tersimpan di perangkat ini akan dihapus. Data kembali ke kondisi awal.',
      confirmLabel: 'Reset',
      destructive: true,
    );
    if (!confirmed || !mounted) {
      return;
    }
    setState(() => _working = true);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final auth = context.read<AuthProvider>();
    try {
      await auth.resetDemoData();
      if (!mounted) {
        return;
      }
      navigator.popUntil((route) => route.isFirst);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(const SnackBar(content: Text('Data demo dikembalikan ke awal.')));
    } catch (_) {
      if (mounted) {
        showAppSnackBar(context, 'Tidak bisa mereset data demo. Coba lagi.', isError: true);
      }
    } finally {
      if (mounted) {
        setState(() => _working = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user;
    if (user == null) {
      return const SizedBox.shrink();
    }
    final content = ListView(
      padding: widget.embedded
          ? const EdgeInsets.fromLTRB(20, 18, 20, 120)
          : const EdgeInsets.fromLTRB(20, 8, 20, 40),
      children: [
        if (widget.embedded) ...[
          Text(
            'Profil',
            style: Theme.of(context).textTheme.displaySmall?.copyWith(fontSize: 32),
          ),
          const SizedBox(height: 6),
          Text(
            'Identitas akun dan pengaturan aplikasi.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13.5),
          ),
          const SizedBox(height: 20),
        ],
        _IdentityCard(user: user),
        const SizedBox(height: 22),
        const _SectionLabel('Akun'),
        _CardBox(
          child: Column(
            children: [
              _AccountRow(
                label: 'Email',
                value: Text(
                  user.email,
                  textAlign: TextAlign.right,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 14,
                    height: 1.35,
                    fontWeight: FontWeight.w600,
                    color: AppColors.ink,
                  ),
                ),
              ),
              const Divider(height: 1),
              _AccountRow(
                label: 'Status',
                value: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const OnlineDot(),
                    const SizedBox(width: 6),
                    Text(
                      'Aktif',
                      style: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 14,
                        height: 1.35,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (kUseMock) ...[
          const SizedBox(height: 22),
          const _SectionLabel('Mode demo'),
          _CardBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: EdgeInsets.only(top: 1),
                      child: Icon(Icons.science_outlined, size: 18, color: AppColors.muted),
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Aplikasi berjalan dengan data demo di perangkat ini. Reset untuk kembali ke akun dan barang contoh.',
                        style: TextStyle(
                          fontFamily: 'PlusJakartaSans',
                          fontSize: 12.5,
                          height: 1.5,
                          color: AppColors.muted,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _working ? null : _resetDemo,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    backgroundColor: AppColors.fill,
                    side: BorderSide.none,
                  ),
                  icon: const Icon(Icons.restart_alt_rounded, size: 19),
                  label: const Text('Reset data demo'),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 26),
        OutlinedButton.icon(
          onPressed: _working ? null : _logout,
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.danger,
            backgroundColor: AppColors.dangerSoft,
            side: BorderSide.none,
            minimumSize: const Size(0, 52),
          ),
          icon: const Icon(Icons.logout_rounded, size: 19),
          label: const Text('Keluar'),
        ),
      ],
    );

    if (widget.embedded) {
      return SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth <= 0 || constraints.maxHeight <= 0) {
              return const SizedBox.shrink();
            }
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: content,
              ),
            );
          },
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth <= 0 || constraints.maxHeight <= 0) {
              return const SizedBox.shrink();
            }
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: content,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _IdentityCard extends StatelessWidget {
  const _IdentityCard({required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final isSeller = user.role.isSeller;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          Container(
            width: 58,
            height: 58,
            alignment: Alignment.center,
            decoration: const BoxDecoration(color: AppColors.ink, shape: BoxShape.circle),
            child: ExcludeSemantics(
              child: Text(
                user.initials,
                style: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 17.5,
                    height: 1.25,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  user.email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 13,
                    height: 1.35,
                    fontWeight: FontWeight.w400,
                    color: AppColors.muted,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: isSeller ? AppColors.accentSoft : AppColors.fill,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    user.role.label,
                    style: TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: 11.5,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      color: isSeller ? AppColors.accentDeep : AppColors.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontSize: 13,
          height: 1.3,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.1,
          color: AppColors.ink,
        ),
      ),
    );
  }
}

class _CardBox extends StatelessWidget {
  const _CardBox({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line),
      ),
      child: Material(
        color: Colors.transparent,
        child: child,
      ),
    );
  }
}

class _AccountRow extends StatelessWidget {
  const _AccountRow({required this.label, required this.value});

  final String label;
  final Widget value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 76,
            child: Text(
              label,
              style: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 13,
                height: 1.35,
                fontWeight: FontWeight.w500,
                color: AppColors.muted,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: value,
            ),
          ),
        ],
      ),
    );
  }
}
