import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class Header extends StatelessWidget implements PreferredSizeWidget {
  const Header({super.key, required this.photoUrl, required this.title, required this.coins, required this.onMenu});

  final String? photoUrl;
  final String title;
  final int coins;
  final VoidCallback onMenu;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      leading: IconButton(icon: CircleAvatar(backgroundImage: (photoUrl != null && photoUrl!.isNotEmpty) ? NetworkImage(photoUrl!) : null, child: (photoUrl == null || photoUrl!.isEmpty) ? const Icon(Icons.person) : null), onPressed: onMenu),
      title: Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 20)),
      centerTitle: true,
      actions: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              const Icon(Icons.emoji_events, color: Colors.amber, size: 20),
              const SizedBox(width: 6),
              Text(coins.toString(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ],
    );
  }
}
