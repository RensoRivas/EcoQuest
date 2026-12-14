import 'package:material_ui/material_ui.dart';

import '../models/home_data.dart';
import '../routes/app_routes.dart';
import '../theme/app_colors.dart';
import 'ecoquest_navigation_bar.dart';
import 'home_header.dart';

void openHomeTab(BuildContext context, int index) => Navigator.of(context)
    .pushNamedAndRemoveUntil(
      AppRoutes.home,
      (_) => false,
      arguments: HomeTabArguments(index),
    );

class RewardsPageShell extends StatelessWidget {
  const RewardsPageShell({
    super.key,
    required this.title,
    required this.child,
    required this.isAdmin,
    required this.preview,
    required this.onTogglePreview,
    this.subtitle = 'Gamificación Sostenible · Cusco',
  });
  final String title;
  final String subtitle;
  final Widget child;
  final bool isAdmin;
  final bool preview;
  final VoidCallback onTogglePreview;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                HomeHeader(
                  location: 'Cusco, Perú',
                  onProfile: () => openHomeTab(context, 4),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Volver',
                      onPressed: () => Navigator.of(context).maybePop(),
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            title,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 40),
                  ],
                ),
                if (isAdmin)
                  Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.softGreen,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          preview ? 'Vista de ciudadano' : 'Modo administrador',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: onTogglePreview,
                        child: Text(
                          preview
                              ? 'Volver a administrador'
                              : 'Ver como ciudadano',
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 10),
                child,
              ],
            ),
          ),
        ),
      ),
    ),
    bottomNavigationBar: EcoQuestNavigationBar(
      selectedIndex: 3,
      onSelected: (index) => openHomeTab(context, index),
    ),
  );
}
