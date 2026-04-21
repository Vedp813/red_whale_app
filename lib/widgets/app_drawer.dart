import 'package:flutter/material.dart';
import '../screens/task_screen.dart';
import '../theme/app_theme.dart';

class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key, required this.auth, required this.photo, required this.displayName});

  final dynamic auth;
  final String? photo;
  final String displayName;

  @override
  Widget build(BuildContext context) {
    final email = (auth.email as String?) ?? '';

    return Drawer(
      backgroundColor: AppTheme.drawerBg,
      width: MediaQuery.of(context).size.width * 0.78,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 28),
              decoration: BoxDecoration(
                color: AppTheme.drawerCard,
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(28),
                  bottomRight: Radius.circular(28),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: AppTheme.whaleCrimson, width: 2.5),
                    ),
                    child: CircleAvatar(
                      radius: 28,
                      backgroundColor: AppTheme.oceanMid,
                      backgroundImage: (photo != null && photo!.isNotEmpty) ? NetworkImage(photo!) : null,
                      child: (photo == null || photo!.isEmpty) ? const Icon(Icons.person_rounded, size: 28, color: Colors.white) : null,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(displayName, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(email, style: const TextStyle(color: AppTheme.textMuted, fontSize: 13)),
                  const SizedBox(height: 16),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(children: [
                _DrawerNavItem(icon: Icons.person_outline_rounded, label: 'Profile', onTap: () => Navigator.pop(context)),
                const SizedBox(height: 6),
                _DrawerNavItem(icon: Icons.task_alt_rounded, label: 'My Tasks', onTap: () => Navigator.pop(context)),
                const SizedBox(height: 6),
                _DrawerNavItem(icon: Icons.bar_chart_rounded, label: 'Progress', onTap: () => Navigator.pop(context)),
                const SizedBox(height: 6),
                _DrawerNavItem(icon: Icons.settings_outlined, label: 'Settings', onTap: () => Navigator.pop(context)),
              ]),
            ),
            const Spacer(),
            const Padding(padding: EdgeInsets.symmetric(horizontal: 24), child: Divider(color: AppTheme.dividerColor, thickness: 0.8)),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              child: _DrawerNavItem(
                icon: Icons.logout_rounded,
                label: 'Log out',
                isDestructive: true,
                onTap: () async {
                  Navigator.pop(context);
                  await auth.signOut();
                  if (context.mounted) Navigator.of(context).pushReplacementNamed('/');
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DrawerNavItem extends StatelessWidget {
  const _DrawerNavItem({required this.icon, required this.label, required this.onTap, this.isDestructive = false});

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isDestructive;

  @override
  Widget build(BuildContext context) {
    final color = isDestructive ? AppTheme.whaleLight : Colors.white;
    final bgColor = isDestructive ? AppTheme.whaleCrimson.withOpacity(0.12) : Colors.white.withOpacity(0.06);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        splashColor: Colors.white10,
        highlightColor: Colors.white10,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(14)),
          child: Row(children: [
            Container(width: 36, height: 36, decoration: BoxDecoration(shape: BoxShape.circle, color: isDestructive ? AppTheme.whaleCrimson.withOpacity(0.20) : Colors.white.withOpacity(0.10)), child: Icon(icon, size: 18, color: color)),
            const SizedBox(width: 14),
            Text(label, style: TextStyle(color: color, fontSize: 15, fontWeight: FontWeight.w500)),
            const Spacer(),
            if (!isDestructive) Icon(Icons.chevron_right_rounded, size: 18, color: AppTheme.textMuted.withOpacity(0.6)),
          ]),
        ),
      ),
    );
  }
}
