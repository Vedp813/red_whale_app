import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'package:material_design_icons_flutter/material_design_icons_flutter.dart';

class Header extends StatelessWidget implements PreferredSizeWidget {
  Header({super.key, required this.photoUrl, required this.title, required this.coins, required this.streak, required this.maxStreak, required this.onMenu});

  final String? photoUrl;
  final String title;
  final int coins;
  final int streak;
  final int maxStreak;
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
              Builder(builder: (iconCtx) {
                return InkWell(
                  onTap: () async {
                    final RenderBox box = iconCtx.findRenderObject() as RenderBox;
                    final Offset offset = box.localToGlobal(Offset.zero);
                    final Size size = box.size;
                    final relative = RelativeRect.fromLTRB(offset.dx, offset.dy + size.height, offset.dx + size.width, offset.dy);
                    await showMenu<int>(
                      context: context,
                      position: relative,
                      color: AppTheme.oceanMid.withOpacity(0.95),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      items: [
                        PopupMenuItem<int>(
                          padding: const EdgeInsets.all(12),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            const Text('Fish Coins', style: TextStyle(color: Colors.white70, fontSize: 13)),
                            const SizedBox(height: 6),
                            Text(coins.toString(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18)),
                          ]),
                        ),
                      ],
                    );
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Row(children: [const Icon(MdiIcons.fish, color: Colors.amber, size: 20), const SizedBox(width: 6), Text(coins.toString(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))]),
                );
              }),
              const SizedBox(width: 12),
              Builder(builder: (iconCtx) {
                return InkWell(
                  onTap: () async {
                    final RenderBox box = iconCtx.findRenderObject() as RenderBox;
                    final Offset offset = box.localToGlobal(Offset.zero);
                    final Size size = box.size;
                    final relative = RelativeRect.fromLTRB(offset.dx, offset.dy + size.height, offset.dx + size.width, offset.dy);
                    await showMenu<int>(
                      context: context,
                      position: relative,
                      color: AppTheme.oceanMid.withOpacity(0.95),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      items: [
                        PopupMenuItem<int>(
                          padding: const EdgeInsets.all(12),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            const Text('Current streak', style: TextStyle(color: Colors.white70, fontSize: 13)),
                            const SizedBox(height: 4),
                            Text(streak.toString(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18)),
                            const SizedBox(height: 8),
                            const Text('Max streak', style: TextStyle(color: Colors.white70, fontSize: 13)),
                            const SizedBox(height: 4),
                            Text(maxStreak.toString(), style: const TextStyle(color: Colors.white70, fontSize: 16)),
                          ]),
                        ),
                      ],
                    );
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Row(children: [const Icon(MdiIcons.fire, color: Colors.redAccent, size: 20), const SizedBox(width: 6), Text(streak.toString(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))]),
                );
              }),
            ],
          ),
        ),
      ],
    );
  }
}
