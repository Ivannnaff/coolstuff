import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/auth_provider.dart';
import '../state/chat_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/badges.dart';
import 'conversations_screen.dart';
import 'explore_screen.dart';
import 'home_screen.dart';
import 'manage_products_screen.dart';
import 'profile_screen.dart';
import 'wishlist_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  void _selectTab(int index) {
    if (index == _index) {
      return;
    }
    setState(() => _index = index);
  }

  void _openWishlist() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WishlistScreen(onExplore: () => _selectTab(1)),
      ),
    );
  }

  void _openProfile() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const ProfileScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    if (user == null) {
      return const SizedBox.shrink();
    }
    final isSeller = user.role.isSeller;

    final tabs = <Widget>[
      HomeScreen(
        onOpenExplore: () => _selectTab(1),
        onOpenManage: () => _selectTab(3),
        onOpenWishlist: _openWishlist,
        onOpenProfile: _openProfile,
      ),
      const ExploreScreen(),
      const ConversationsScreen(),
      if (isSeller) const ManageProductsScreen() else const ProfileScreen(embedded: true),
    ];

    final destinations = <_NavDestination>[
      const _NavDestination(
        label: 'Beranda',
        icon: Icons.home_outlined,
        selectedIcon: Icons.home_rounded,
      ),
      const _NavDestination(
        label: 'Jelajah',
        icon: Icons.explore_outlined,
        selectedIcon: Icons.explore_rounded,
      ),
      const _NavDestination(
        label: 'Chat',
        icon: Icons.chat_bubble_outline_rounded,
        selectedIcon: Icons.chat_bubble_rounded,
        showsUnread: true,
      ),
      if (isSeller)
        const _NavDestination(
          label: 'Kelola',
          icon: Icons.inventory_2_outlined,
          selectedIcon: Icons.inventory_2_rounded,
        )
      else
        const _NavDestination(
          label: 'Profil',
          icon: Icons.person_outline_rounded,
          selectedIcon: Icons.person_rounded,
        ),
    ];

    return Scaffold(
      extendBody: true,
      body: IndexedStack(index: _index, children: tabs),
      bottomNavigationBar: _FloatingNavBar(
        destinations: destinations,
        selectedIndex: _index,
        onSelected: _selectTab,
      ),
    );
  }
}

class _NavDestination {
  const _NavDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    this.showsUnread = false,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final bool showsUnread;
}

class _FloatingNavBar extends StatelessWidget {
  const _FloatingNavBar({
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<_NavDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final unread = context.select<ChatProvider, int>((chat) => chat.totalUnread);

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(32),
          border: Border.all(color: AppColors.line),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              for (var index = 0; index < destinations.length; index++)
                Expanded(
                  child: _NavButton(
                    destination: destinations[index],
                    selected: index == selectedIndex,
                    badgeCount: destinations[index].showsUnread ? unread : 0,
                    onTap: () => onSelected(index),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.destination,
    required this.selected,
    required this.badgeCount,
    required this.onTap,
  });

  final _NavDestination destination;
  final bool selected;
  final int badgeCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final semanticLabel = badgeCount > 0
        ? '${destination.label}, $badgeCount belum dibaca'
        : destination.label;
    final foreground = selected ? AppColors.gold : AppColors.muted;

    return Semantics(
      button: true,
      selected: selected,
      label: semanticLabel,
      onTap: onTap,
      child: ExcludeSemantics(
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(24),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              height: 48,
              decoration: BoxDecoration(
                color: selected ? AppColors.darkSurface : Colors.transparent,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Icon(
                        selected ? destination.selectedIcon : destination.icon,
                        size: 21,
                        color: foreground,
                      ),
                      if (badgeCount > 0)
                        Positioned(
                          top: -7,
                          right: -13,
                          child: CountBadge(count: badgeCount, outlined: selected),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    destination.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 10.5,
                      height: 1.15,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                      color: foreground,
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
