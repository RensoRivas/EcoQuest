import 'package:material_ui/material_ui.dart';

import '../models/home_data.dart';
import '../theme/app_colors.dart';

class HomeShortcuts extends StatelessWidget {
  const HomeShortcuts({
    super.key,
    required this.shortcuts,
    required this.onOpen,
  });

  final List<HomeShortcut> shortcuts;
  final ValueChanged<HomeModule> onOpen;

  static IconData iconFor(HomeModule module) => switch (module) {
    HomeModule.ecopoints => Icons.location_on_outlined,
    HomeModule.guide => Icons.menu_book_outlined,
    HomeModule.collection => Icons.local_shipping_outlined,
    HomeModule.rewards => Icons.redeem_outlined,
    HomeModule.profile => Icons.person_outline_rounded,
  };

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              '¿Qué deseas hacer hoy?',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${shortcuts.length} accesos',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
      const SizedBox(height: 12),
      for (var index = 0; index < shortcuts.length; index += 2)
        Padding(
          padding: EdgeInsets.only(
            bottom: index + 2 < shortcuts.length ? 12 : 0,
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _card(context, shortcuts[index])),
                const SizedBox(width: 12),
                Expanded(
                  child: index + 1 < shortcuts.length
                      ? _card(context, shortcuts[index + 1])
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ),
    ],
  );

  Widget _card(BuildContext context, HomeShortcut shortcut) => Material(
    color: AppColors.card,
    borderRadius: BorderRadius.circular(20),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      key: ValueKey('shortcut-${shortcut.module.name}'),
      onTap: () => onOpen(shortcut.module),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.softGreen,
                shape: BoxShape.circle,
              ),
              child: Icon(
                iconFor(shortcut.module),
                color: AppColors.primary,
                size: 24,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              shortcut.module.title,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              shortcut.description,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    ),
  );
}
