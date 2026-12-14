import 'package:material_ui/material_ui.dart';

import '../models/collection.dart';
import '../services/collection_repository.dart';
import '../theme/app_colors.dart';
import '../widgets/collection_calendar.dart';
import '../widgets/collection_components.dart';
import '../widgets/home_card.dart';

class CollectionScheduleScreen extends StatefulWidget {
  const CollectionScheduleScreen({
    super.key,
    required this.repository,
    required this.sector,
    required this.initialSlot,
    required this.onConfirm,
  });
  final CollectionRepository repository;
  final String sector;
  final CollectionSlot? initialSlot;
  final ValueChanged<CollectionSlot> onConfirm;
  @override
  State<CollectionScheduleScreen> createState() =>
      _CollectionScheduleScreenState();
}

class _CollectionScheduleScreenState extends State<CollectionScheduleScreen> {
  late DateTime _month;
  DateTime? _day;
  String? _slotId;
  @override
  void initState() {
    super.initState();
    final now = widget.repository.now();
    final initial = widget.initialSlot;
    _day = initial != null && initial.startsAt.isAfter(now)
        ? initial.date
        : null;
    _slotId = _day == null ? null : initial?.id;
    _month = DateTime((_day ?? now).year, (_day ?? now).month);
  }

  bool _available(DateTime date) => widget.repository.slots.any(
    (s) =>
        s.sector == widget.sector &&
        collectionDateKey(s.date) == collectionDateKey(date) &&
        widget.repository.available(s),
  );
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.repository,
    builder: (context, _) {
      final slots =
          widget.repository.slots
              .where(
                (s) =>
                    s.sector == widget.sector &&
                    _day != null &&
                    collectionDateKey(s.date) == collectionDateKey(_day!),
              )
              .toList()
            ..sort((a, b) => a.startMinute.compareTo(b.startMinute));
      final selected = slots
          .where((s) => s.id == _slotId && widget.repository.available(s))
          .firstOrNull;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HomeCard(
            color: AppColors.softGreen,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Elige el mejor momento',
                  style: TextStyle(
                    color: AppColors.primary,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Programa la recolección en ${widget.sector}. Los horarios y cupos son demostrativos.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          CollectionSection(
            title: 'Selecciona una fecha',
            icon: Icons.calendar_month_outlined,
            child: CollectionCalendar(
              month: _month,
              today: widget.repository.now(),
              selected: _day,
              isAvailable: _available,
              onMonthChanged: (month) => setState(() => _month = month),
              onSelect: (day) => setState(() {
                _day = day;
                _slotId = null;
              }),
            ),
          ),
          const SizedBox(height: 14),
          CollectionSection(
            title: 'Horarios disponibles',
            icon: Icons.access_time,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_day == null)
                  const Text(
                    'Selecciona una fecha disponible para consultar los horarios.',
                  ),
                if (_day != null && slots.isEmpty)
                  const Text(
                    'No hay horarios configurados para este día y sector.',
                  ),
                for (final slot in slots)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _slotCard(slot),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          CollectionSection(
            title: 'Resumen de programación',
            icon: Icons.event_available_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CollectionInfoLine(
                  icon: Icons.location_on_outlined,
                  text: widget.sector,
                ),
                CollectionInfoLine(
                  icon: Icons.calendar_today_outlined,
                  text: _day == null
                      ? 'Fecha por seleccionar'
                      : collectionDateLabel(_day!),
                ),
                CollectionInfoLine(
                  icon: Icons.schedule,
                  text: selected?.timeLabel ?? 'Horario por seleccionar',
                ),
                const SizedBox(height: 12),
                const Text(
                  'El cupo se reserva al registrar la solicitud. La recolección requiere confirmación del equipo.',
                  style: TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          FilledButton(
            key: const ValueKey('confirm-collection-schedule'),
            onPressed: selected == null
                ? null
                : () => widget.onConfirm(selected),
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Confirmar fecha y horario',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ],
      );
    },
  );
  Widget _slotCard(CollectionSlot slot) {
    final available = widget.repository.available(slot);
    final active = slot.id == _slotId && available;
    final remaining = widget.repository.remaining(slot);
    return Material(
      color: active ? AppColors.softGreen : AppColors.background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: active ? AppColors.primary : const Color(0xFFDFE5E1),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('collection-slot-${slot.id}'),
        onTap: available ? () => setState(() => _slotId = slot.id) : null,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(
                active ? Icons.radio_button_checked : Icons.radio_button_off,
                color: available ? AppColors.primary : Colors.grey,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      slot.timeLabel,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: available ? AppColors.primary : Colors.grey,
                      ),
                    ),
                    Text(
                      !slot.enabled
                          ? 'No disponible'
                          : !slot.startsAt.isAfter(widget.repository.now())
                          ? 'Horario finalizado'
                          : remaining == 0
                          ? 'Agotado'
                          : '$remaining ${remaining == 1 ? "cupo disponible" : "cupos disponibles"}',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
