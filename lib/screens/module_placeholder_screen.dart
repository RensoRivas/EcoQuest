import 'package:material_ui/material_ui.dart';

import '../models/home_data.dart';
import '../theme/app_colors.dart';
import '../widgets/home_shortcuts.dart';

/// Destino de presentación sin operaciones ni datos de una cuenta real.
class ModulePlaceholder extends StatelessWidget {
  const ModulePlaceholder({super.key, required this.module});

  final HomeModule module;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.all(24),
    child: Column(
      children: [
        const SizedBox(height: 48),
        Icon(HomeShortcuts.iconFor(module), color: AppColors.primary, size: 56),
        const SizedBox(height: 20),
        Text(
          module.title,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        const Text(
          'Este módulo estará disponible próximamente.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        const Text(
          'Vista provisional del prototipo EcoQuest.',
          textAlign: TextAlign.center,
        ),
      ],
    ),
  );
}

class ModulePlaceholderScreen extends StatelessWidget {
  const ModulePlaceholderScreen({super.key, required this.module});

  final HomeModule module;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(module.title),
      automaticallyImplyLeading: false,
      leading: IconButton(
        tooltip: 'Volver al inicio',
        onPressed: () => Navigator.of(context).pop(),
        icon: const Icon(Icons.arrow_back_rounded),
      ),
    ),
    body: SafeArea(child: ModulePlaceholder(module: module)),
  );
}
