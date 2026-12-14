import 'package:material_ui/material_ui.dart';

import '../models/ecopoint.dart';
import '../theme/app_colors.dart';
import 'home_card.dart';

class EcopointDetailSection extends StatelessWidget {
  const EcopointDetailSection({
    super.key,
    required this.title,
    required this.icon,
    required this.child,
    this.onEdit,
  });
  final String title;
  final IconData icon;
  final Widget child;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) => HomeCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(icon, color: AppColors.primary, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ),
            if (onEdit != null)
              IconButton(
                tooltip: 'Editar $title',
                onPressed: onEdit,
                icon: const Icon(
                  Icons.edit_outlined,
                  size: 20,
                  color: AppColors.primary,
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        child,
      ],
    ),
  );
}

class EcopointSchedule extends StatelessWidget {
  const EcopointSchedule({super.key, required this.point});
  final Ecopoint point;
  static const days = [
    'Lunes',
    'Martes',
    'Miércoles',
    'Jueves',
    'Viernes',
    'Sábados',
    'Domingos',
  ];

  @override
  Widget build(BuildContext context) {
    final weekdays = [
      for (var day = 1; day <= 5; day++)
        point.dailyOpeningHours[day] ?? 'No registrado',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Horario: ${point.openingHours}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 10),
        if (weekdays.toSet().length == 1)
          _row('Lunes a viernes', weekdays.first)
        else
          for (var day = 1; day <= 5; day++)
            _row(days[day - 1], weekdays[day - 1]),
        _row('Sábados', point.dailyOpeningHours[6] ?? 'No registrado'),
        _row('Domingos', point.dailyOpeningHours[7] ?? 'No registrado'),
        if (point.dailyOpeningHours.isEmpty)
          const Text(
            'El horario anterior no estaba desglosado por día.',
            style: TextStyle(fontSize: 11),
          ),
        if (point.isDemonstrative)
          const Text(
            'Horarios simulados del prototipo.',
            style: TextStyle(fontSize: 11, color: AppColors.primary),
          ),
      ],
    );
  }

  Widget _row(String label, String hours) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: 12,
      runSpacing: 4,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        Text(hours),
      ],
    ),
  );
}

class EcopointMaterialList extends StatelessWidget {
  const EcopointMaterialList({super.key, required this.point});
  final Ecopoint point;

  static IconData iconFor(RecyclingMaterial material) => switch (material) {
    RecyclingMaterial.plastic => Icons.recycling_rounded,
    RecyclingMaterial.paper => Icons.description_outlined,
    RecyclingMaterial.glass => Icons.wine_bar_outlined,
    RecyclingMaterial.metal => Icons.inventory_2_outlined,
    RecyclingMaterial.organic => Icons.eco_outlined,
  };

  static String descriptionFor(RecyclingMaterial material) =>
      switch (material) {
        RecyclingMaterial.plastic =>
          'Consulta los tipos de plástico que recibe el punto.',
        RecyclingMaterial.paper =>
          'Consulta las condiciones de recepción de papel y cartón.',
        RecyclingMaterial.glass =>
          'Consulta qué envases de vidrio se pueden entregar.',
        RecyclingMaterial.metal =>
          'Consulta los tipos de metal que se pueden entregar.',
        RecyclingMaterial.organic =>
          'Consulta qué residuos orgánicos admite el punto.',
      };

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final material in point.acceptedMaterials)
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: const BoxDecoration(
                  color: AppColors.softGreen,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  iconFor(material),
                  size: 22,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      material.label,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      descriptionFor(material),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 5),
                    Text(
                      point.ecoPointsPerKg[material] == null
                          ? 'EcoPuntos/kg no configurados'
                          : '${_format(point.ecoPointsPerKg[material]!)} EcoPuntos/kg',
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      const Text(
        'Valores demostrativos y configurables. Esta consulta no incrementa tu saldo.',
        style: TextStyle(fontSize: 11, color: AppColors.primary),
      ),
    ],
  );

  String _format(double value) => value == value.truncateToDouble()
      ? value.toInt().toString()
      : value.toString();
}
