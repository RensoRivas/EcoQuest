import 'package:material_ui/material_ui.dart';

import '../models/collection.dart';
import '../theme/app_colors.dart';

/// Calendario mensual sin fechas fijas; la disponibilidad la decide el repositorio.
class CollectionCalendar extends StatelessWidget {
  const CollectionCalendar({
    super.key,
    required this.month,
    required this.today,
    required this.selected,
    required this.isAvailable,
    required this.onSelect,
    required this.onMonthChanged,
    this.allowUnavailable = false,
  });
  final DateTime month;
  final DateTime today;
  final DateTime? selected;
  final bool Function(DateTime) isAvailable;
  final ValueChanged<DateTime> onSelect;
  final ValueChanged<DateTime> onMonthChanged;
  final bool allowUnavailable;
  @override
  Widget build(BuildContext context) {
    final first = DateTime(month.year, month.month);
    final count = DateTime(month.year, month.month + 1, 0).day;
    final offset = first.weekday - 1;
    final cells = ((offset + count + 6) ~/ 7) * 7;
    final minimum = DateTime(today.year, today.month);
    final maximum = DateTime(today.year, today.month + 12);
    return Column(
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Mes anterior',
              onPressed: first.isAfter(minimum)
                  ? () => onMonthChanged(DateTime(month.year, month.month - 1))
                  : null,
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Text(
                '${collectionMonths[month.month - 1]} ${month.year}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Mes siguiente',
              onPressed: first.isBefore(maximum)
                  ? () => onMonthChanged(DateTime(month.year, month.month + 1))
                  : null,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        Row(
          children: [
            for (final label in ['L', 'M', 'M', 'J', 'V', 'S', 'D'])
              Expanded(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
          ],
        ),
        for (var row = 0; row < cells ~/ 7; row++)
          Row(
            children: [
              for (var column = 0; column < 7; column++)
                Expanded(
                  child: _cell(context, row * 7 + column - offset + 1, count),
                ),
            ],
          ),
        const SizedBox(height: 10),
        const Wrap(
          spacing: 12,
          runSpacing: 6,
          children: [
            _CalendarLegend(color: AppColors.softGreen, text: 'Disponible'),
            _CalendarLegend(color: Color(0xFFE7E9EC), text: 'No disponible'),
            _CalendarLegend(color: AppColors.primary, text: 'Seleccionada'),
          ],
        ),
      ],
    );
  }

  Widget _cell(BuildContext context, int day, int count) {
    if (day < 1 || day > count) return const SizedBox(height: 42);
    final date = DateTime(month.year, month.month, day);
    final past = date.isBefore(collectionDay(today));
    final available = !past && isAvailable(date);
    final active =
        selected != null &&
        collectionDateKey(selected!) == collectionDateKey(date);
    final enabled = !past && (available || allowUnavailable);
    return Padding(
      padding: const EdgeInsets.all(2),
      child: Semantics(
        label:
            '${collectionDateLabel(date)}, ${available ? "disponible" : "no disponible"}',
        selected: active,
        button: true,
        enabled: enabled,
        child: Material(
          color: active
              ? AppColors.primary
              : available
              ? AppColors.softGreen
              : const Color(0xFFE7E9EC),
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            key: ValueKey('collection-day-${collectionDateKey(date)}'),
            borderRadius: BorderRadius.circular(10),
            onTap: enabled ? () => onSelect(date) : null,
            child: SizedBox(
              height: 38,
              child: Center(
                child: Text(
                  '$day',
                  style: TextStyle(
                    fontSize: 13,
                    color: active
                        ? Colors.white
                        : past
                        ? const Color(0xFF949B98)
                        : AppColors.primary,
                    fontWeight: active ? FontWeight.w800 : FontWeight.w500,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CalendarLegend extends StatelessWidget {
  const _CalendarLegend({required this.color, required this.text});
  final Color color;
  final String text;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 9,
        height: 9,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 4),
      Text(text, style: const TextStyle(fontSize: 10)),
    ],
  );
}
