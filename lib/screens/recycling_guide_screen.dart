import 'package:material_ui/material_ui.dart';

import '../models/recycling_guide.dart';
import '../services/app_services.dart';
import '../services/home_demo_data.dart';
import '../theme/app_colors.dart';
import '../widgets/home_card.dart';
import '../widgets/home_header.dart';
import '../widgets/recycling_bins_illustration.dart';
import '../widgets/recycling_category_card.dart';
import '../widgets/recycling_guide_editor.dart';

class RecyclingGuideScreen extends StatefulWidget {
  const RecyclingGuideScreen({
    super.key,
    required this.onBack,
    required this.onProfile,
  });
  final VoidCallback onBack;
  final VoidCallback onProfile;
  @override
  State<RecyclingGuideScreen> createState() => _RecyclingGuideScreenState();
}

class _RecyclingGuideScreenState extends State<RecyclingGuideScreen> {
  AppServices? _services;
  GuideMaterial _selected = GuideMaterial.plastic;
  bool _preview = false;
  bool _loading = true;
  String? _error;
  bool get _canEdit =>
      mounted &&
      _services!.session.isAdmin &&
      !_preview &&
      !_loading &&
      _error == null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final services = AppScope.of(context);
    if (_services == services) return;
    _services = services;
    _loading = true;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await _services!.recyclingGuide.load();
      if (mounted) setState(() => _loading = false);
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'No se pudo leer la guía guardada. Tus datos no se han reemplazado.';
        });
      }
    }
  }

  void _edit(
    String title,
    List<GuideEditField> fields,
    Future<void> Function(List<String>) save, {
    Future<void> Function()? delete,
  }) {
    if (!_canEdit) return;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => RecyclingGuideEditor(
        title: title,
        fields: fields,
        session: _services!.session,
        editingAllowed: () => _canEdit,
        onSave: save,
        onDelete: delete,
      ),
    );
  }

  Future<void> _updateCategory(
    GuideMaterial material,
    RecyclingGuide Function(RecyclingGuide) change,
  ) => _services!.recyclingGuide.update(
    (document) => document.copyWith(
      categories: [
        for (final category in document.categories)
          category.material == material ? change(category) : category,
      ],
    ),
    editingAllowed: () => _canEdit,
  );

  void _editEducation(GuideDocument document) => _edit(
    'Educación ambiental',
    [
      GuideEditField('Título', document.educationTitle),
      GuideEditField(
        'Descripción',
        document.educationDescription,
        multiline: true,
      ),
    ],
    (values) => _services!.recyclingGuide.update(
      (current) => current.copyWith(
        educationTitle: values[0],
        educationDescription: values[1],
      ),
      editingAllowed: () => _canEdit,
    ),
  );

  void _editDescription(RecyclingGuide category) => _edit(
    'Descripción de ${category.name}',
    [
      GuideEditField('Descripción breve', category.summary),
      GuideEditField('Descripción', category.description, multiline: true),
    ],
    (values) => _updateCategory(
      category.material,
      (current) => current.copyWith(summary: values[0], description: values[1]),
    ),
  );

  void _editWaste(RecyclingGuide category, [int? index]) {
    final original = index == null ? null : category.accepted[index];
    List<GuideWaste> changed(RecyclingGuide current, GuideWaste? next) {
      final items = [...current.accepted];
      if (original == null) {
        items.add(next!);
      } else {
        final position = items.indexOf(original);
        if (position < 0) {
          throw StateError('El residuo cambió. Vuelve a abrir el editor.');
        }
        if (next == null) {
          items.removeAt(position);
        } else {
          items[position] = next;
        }
      }
      return items;
    }

    _edit(
      original == null ? 'Agregar residuo' : 'Editar residuo',
      [
        GuideEditField('Nombre', original?.name ?? ''),
        GuideEditField(
          'Descripción',
          original?.description ?? '',
          multiline: true,
        ),
        GuideEditField(
          'Clasificación (opcional)',
          original?.classification ?? '',
          optional: true,
        ),
      ],
      (values) => _updateCategory(
        category.material,
        (current) => current.copyWith(
          accepted: changed(
            current,
            GuideWaste(
              name: values[0],
              description: values[1],
              classification: values[2],
            ),
          ),
        ),
      ),
      delete: original == null
          ? null
          : () => _updateCategory(
              category.material,
              (current) => current.copyWith(accepted: changed(current, null)),
            ),
    );
  }

  void _editWarning(RecyclingGuide category, [int? index]) {
    final original = index == null ? null : category.warnings[index];
    List<String> changed(RecyclingGuide current, String? next) {
      final items = [...current.warnings];
      if (index == null) {
        items.add(next!);
      } else {
        if (index >= items.length || items[index] != original) {
          throw StateError('La advertencia cambió. Vuelve a abrir el editor.');
        }
        if (next == null) {
          items.removeAt(index);
        } else {
          items[index] = next;
        }
      }
      return items;
    }

    _edit(
      index == null ? 'Agregar advertencia' : 'Editar advertencia',
      [GuideEditField('Advertencia', original ?? '', multiline: true)],
      (values) => _updateCategory(
        category.material,
        (current) => current.copyWith(warnings: changed(current, values[0])),
      ),
      delete: index == null
          ? null
          : () => _updateCategory(
              category.material,
              (current) => current.copyWith(warnings: changed(current, null)),
            ),
    );
  }

  Widget _pencil(String tooltip, VoidCallback onTap) => IconButton(
    tooltip: tooltip,
    onPressed: onTap,
    iconSize: 17,
    visualDensity: VisualDensity.compact,
    icon: const Icon(Icons.edit_outlined, color: AppColors.primary),
  );

  Widget _badge(String text, IconData icon) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: AppColors.softGreen,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Wrap(
      spacing: 5,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Icon(icon, size: 15, color: AppColors.primary),
        Text(
          text,
          style: const TextStyle(
            fontSize: 11,
            color: AppColors.primary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );

  Widget _education(GuideDocument document) => HomeCard(
    color: AppColors.softGreen,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 3, right: 8),
              child: Icon(
                Icons.eco_outlined,
                color: AppColors.primary,
                size: 23,
              ),
            ),
            Expanded(
              child: Text(
                document.educationTitle,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (_canEdit)
              _pencil(
                'Editar educación ambiental',
                () => _editEducation(document),
              ),
          ],
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            final text = Text(
              document.educationDescription,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AppColors.primary, height: 1.5),
            );
            if (constraints.maxWidth < 400 ||
                MediaQuery.textScalerOf(context).scale(14) > 18) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  text,
                  const SizedBox(height: 12),
                  const Align(
                    alignment: Alignment.centerRight,
                    child: RecyclingBinsIllustration(),
                  ),
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: text),
                const SizedBox(width: 12),
                const RecyclingBinsIllustration(),
              ],
            );
          },
        ),
      ],
    ),
  );

  Widget _categories(List<RecyclingGuide> categories) => Column(
    children: [
      for (var index = 0; index < categories.length; index += 2)
        Padding(
          padding: EdgeInsets.only(bottom: index < 4 ? 10 : 0),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _category(categories[index])),
                if (index + 1 < categories.length) ...[
                  const SizedBox(width: 10),
                  Expanded(child: _category(categories[index + 1])),
                ],
              ],
            ),
          ),
        ),
    ],
  );

  Widget _category(RecyclingGuide category) => RecyclingCategoryCard(
    key: ValueKey('guide-${category.material.name}'),
    guide: category,
    selected: category.material == _selected,
    onTap: () => setState(() => _selected = category.material),
  );

  Widget _details(RecyclingGuide category) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          _badge('Categoría activa', Icons.radio_button_checked),
          _badge('Reciclable', Icons.recycling_rounded),
        ],
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
            child: Text(
              category.name,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          if (_canEdit)
            _pencil(
              'Editar descripción de ${category.name}',
              () => _editDescription(category),
            ),
        ],
      ),
      const SizedBox(height: 6),
      Text(
        category.description,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.5),
      ),
      const SizedBox(height: 16),
      Row(
        children: [
          Expanded(
            child: Text(
              'Residuos aceptados',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          if (_canEdit)
            IconButton(
              tooltip: 'Agregar residuo',
              onPressed: () => _editWaste(category),
              icon: const Icon(
                Icons.add_circle_outline,
                color: AppColors.primary,
                size: 21,
              ),
            ),
        ],
      ),
      const SizedBox(height: 8),
      if (category.accepted.isEmpty)
        const Text('Aún no hay residuos registrados en esta categoría.'),
      for (var i = 0; i < category.accepted.length; i++) ...[
        _waste(category, i),
        const SizedBox(height: 8),
      ],
      const SizedBox(height: 4),
      HomeCard(
        color: const Color(0xFFFFF4D6),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  color: Color(0xFF956508),
                  size: 23,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Ten en cuenta',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: const Color(0xFF75500B),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (_canEdit)
                  IconButton(
                    tooltip: 'Agregar advertencia',
                    onPressed: () => _editWarning(category),
                    icon: const Icon(Icons.add_circle_outline, size: 20),
                  ),
              ],
            ),
            if (category.warnings.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('Sin advertencias adicionales.'),
              ),
            for (var i = 0; i < category.warnings.length; i++)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        '• ${category.warnings[i]}',
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.5,
                          color: Color(0xFF75500B),
                        ),
                      ),
                    ),
                    if (_canEdit)
                      _pencil(
                        'Editar advertencia ${i + 1}',
                        () => _editWarning(category, i),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Text(
        'Confirma los materiales aceptados y las condiciones de entrega con tu punto de reciclaje.',
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ],
  );

  Widget _waste(RecyclingGuide category, int index) {
    final waste = category.accepted[index];
    return HomeCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(Icons.check_circle, color: AppColors.primary, size: 21),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  waste.name,
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 5),
                Text(
                  waste.description,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(height: 1.5),
                ),
                if (waste.classification.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _badge(waste.classification, Icons.recycling_rounded),
                ],
              ],
            ),
          ),
          if (_canEdit)
            _pencil(
              'Editar residuo ${index + 1}',
              () => _editWaste(category, index),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      _services!.session,
      _services!.recyclingGuide,
    ]),
    builder: (context, _) {
      final document = _services!.recyclingGuide.document;
      final categories = [
        for (final material in GuideMaterial.values)
          document.categories.firstWhere((c) => c.material == material),
      ];
      final category = categories.firstWhere((c) => c.material == _selected);
      return SingleChildScrollView(
        key: const PageStorageKey('recycling-guide'),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                HomeHeader(
                  location: HomeDemoData.dashboard.location,
                  onProfile: widget.onProfile,
                ),
                const SizedBox(height: 12),
                Stack(
                  alignment: Alignment.center,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 48),
                      child: Column(
                        children: [
                          Text(
                            'Guía de reciclaje',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Cusco Sostenible',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: AppColors.primary),
                          ),
                        ],
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: IconButton(
                        tooltip: 'Volver al inicio',
                        onPressed: widget.onBack,
                        icon: const Icon(Icons.arrow_back_rounded),
                      ),
                    ),
                  ],
                ),
                if (_services!.session.isAdmin) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _badge(
                        _preview ? 'Vista de ciudadano' : 'Modo administrador',
                        _preview
                            ? Icons.visibility_outlined
                            : Icons.admin_panel_settings_outlined,
                      ),
                      TextButton(
                        onPressed: () => setState(() => _preview = !_preview),
                        child: Text(
                          _preview
                              ? 'Volver a administrador'
                              : 'Ver como ciudadano',
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 14),
                if (_loading)
                  const Center(child: CircularProgressIndicator())
                else if (_error != null)
                  HomeCard(
                    child: Column(
                      children: [
                        Text(_error!),
                        TextButton(
                          onPressed: _load,
                          child: const Text('Reintentar'),
                        ),
                      ],
                    ),
                  )
                else ...[
                  _education(document),
                  const SizedBox(height: 18),
                  Text(
                    'Explora por categoría',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  _categories(categories),
                  const SizedBox(height: 18),
                  _details(category),
                ],
              ],
            ),
          ),
        ),
      );
    },
  );
}
