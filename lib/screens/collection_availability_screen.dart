import 'package:material_ui/material_ui.dart';

import '../models/collection.dart';
import '../services/collection_repository.dart';
import '../theme/app_colors.dart';
import '../widgets/collection_calendar.dart';
import '../widgets/collection_components.dart';
import '../widgets/home_card.dart';

class CollectionAvailabilityScreen extends StatefulWidget {
  const CollectionAvailabilityScreen({
    super.key,
    required this.repository,
    required this.canEdit,
  });
  final CollectionRepository repository;
  final bool Function() canEdit;
  @override
  State<CollectionAvailabilityScreen> createState() =>
      _CollectionAvailabilityScreenState();
}

class _CollectionAvailabilityScreenState
    extends State<CollectionAvailabilityScreen> {
  late DateTime _day;
  late DateTime _month;
  String _sector = collectionSectors.first;
  @override
  void initState() {
    super.initState();
    _day = collectionDay(widget.repository.now());
    _month = DateTime(_day.year, _day.month);
  }

  Future<void> _edit([CollectionSlot? slot]) => showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _SlotEditor(
      repository: widget.repository,
      canEdit: widget.canEdit,
      day: _day,
      sector: _sector,
      slot: slot,
    ),
  );
  @override
  Widget build(BuildContext context) {
    if (!widget.canEdit()) {
      return const HomeCard(
        child: Text('Esta opción requiere permisos de administrador.'),
      );
    }
    final slots =
        widget.repository.slots
            .where(
              (s) =>
                  s.sector == _sector &&
                  collectionDateKey(s.date) == collectionDateKey(_day),
            )
            .toList()
          ..sort((a, b) => a.startMinute.compareTo(b.startMinute));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const HomeCard(
          color: AppColors.softGreen,
          child: Text(
            'Agenda simulada del prototipo. Configura fechas, horarios y cupos por sector. Desactivar un horario evita nuevas reservas y conserva las solicitudes existentes.',
          ),
        ),
        const SizedBox(height: 14),
        DropdownButtonFormField<String>(
          initialValue: _sector,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Sector'),
          items: [
            for (final sector in collectionSectors)
              DropdownMenuItem(value: sector, child: Text(sector)),
          ],
          onChanged: (value) {
            if (value != null) setState(() => _sector = value);
          },
        ),
        const SizedBox(height: 14),
        CollectionSection(
          title: 'Configurar fecha',
          icon: Icons.calendar_month_outlined,
          child: CollectionCalendar(
            month: _month,
            today: widget.repository.now(),
            selected: _day,
            allowUnavailable: true,
            isAvailable: (date) => widget.repository.slots.any(
              (s) =>
                  s.sector == _sector &&
                  collectionDateKey(s.date) == collectionDateKey(date) &&
                  widget.repository.available(s),
            ),
            onSelect: (date) => setState(() => _day = date),
            onMonthChanged: (month) => setState(() => _month = month),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Horarios del ${collectionDateLabel(_day)}',
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        if (slots.isEmpty)
          const HomeCard(
            child: Text(
              'Fecha no disponible: agrega al menos un horario para habilitarla.',
            ),
          ),
        for (final slot in slots)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: HomeCard(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const Icon(Icons.schedule, color: AppColors.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          slot.timeLabel,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          '${widget.repository.reserved(slot.id)} reservas / ${slot.capacity} cupos',
                          style: const TextStyle(fontSize: 12),
                        ),
                        Text(
                          slot.enabled ? 'Habilitado' : 'No disponible',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Editar horario ${slot.timeLabel}',
                    onPressed: slot.startsAt.isAfter(widget.repository.now())
                        ? () => _edit(slot)
                        : null,
                    icon: const Icon(Icons.edit_outlined, size: 20),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: widget.canEdit() ? () => _edit() : null,
          icon: const Icon(Icons.add),
          label: const Text('Agregar horario'),
        ),
      ],
    );
  }
}

class _SlotEditor extends StatefulWidget {
  const _SlotEditor({
    required this.repository,
    required this.canEdit,
    required this.day,
    required this.sector,
    this.slot,
  });
  final CollectionRepository repository;
  final bool Function() canEdit;
  final DateTime day;
  final String sector;
  final CollectionSlot? slot;
  @override
  State<_SlotEditor> createState() => _SlotEditorState();
}

class _SlotEditorState extends State<_SlotEditor> {
  final _form = GlobalKey<FormState>();
  late final _capacity = TextEditingController(
    text: '${widget.slot?.capacity ?? 5}',
  );
  late int _start = widget.slot?.startMinute ?? 540;
  late int _end = widget.slot?.endMinute ?? 660;
  late bool _enabled = widget.slot?.enabled ?? true;
  bool _saving = false;
  String? _error;
  @override
  void dispose() {
    _capacity.dispose();
    super.dispose();
  }

  Future<void> _time(bool start) async {
    final minute = start ? _start : _end;
    final value = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minute ~/ 60, minute: minute % 60),
    );
    if (value != null && mounted && widget.canEdit()) {
      setState(() {
        if (start) {
          _start = value.hour * 60 + value.minute;
        } else {
          _end = value.hour * 60 + value.minute;
        }
      });
    }
  }

  Future<void> _save() async {
    if (_saving || !widget.canEdit() || !_form.currentState!.validate()) return;
    if (_end <= _start) {
      setState(
        () => _error = 'La hora de fin debe ser posterior a la hora de inicio.',
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.repository.saveSlot(
        CollectionSlot(
          id: CollectionSlot.identifier(
            widget.day,
            widget.sector,
            _start,
            _end,
          ),
          date: widget.day,
          sector: widget.sector,
          startMinute: _start,
          endMinute: _end,
          capacity: int.parse(_capacity.text.trim()),
          enabled: _enabled,
        ),
        editingId: widget.slot?.id,
        editingAllowed: widget.canEdit,
      );
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = error is StateError
              ? error.message.toString()
              : 'No se pudo guardar la agenda. Inténtalo de nuevo.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.repository.session,
    builder: (context, _) => PopScope(
      canPop: !_saving,
      child: AlertDialog(
        title: Text(
          widget.slot == null ? 'Agregar horario' : 'Editar disponibilidad',
        ),
        content: SingleChildScrollView(
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${collectionDateLabel(widget.day)}\n${widget.sector} · Hora de Cusco',
                ),
                const SizedBox(height: 14),
                OutlinedButton(
                  onPressed: widget.slot == null && !_saving && widget.canEdit()
                      ? () => _time(true)
                      : null,
                  child: Text('Inicio: ${collectionTimeLabel(_start)}'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: widget.slot == null && !_saving && widget.canEdit()
                      ? () => _time(false)
                      : null,
                  child: Text('Fin: ${collectionTimeLabel(_end)}'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _capacity,
                  enabled: !_saving && widget.canEdit(),
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Cupos totales'),
                  validator: (text) {
                    final value = int.tryParse((text ?? '').trim());
                    return value == null || value < 0 || value > 1000
                        ? 'Ingresa entre 0 y 1000 cupos'
                        : null;
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Horario habilitado'),
                  value: _enabled,
                  onChanged: _saving || !widget.canEdit()
                      ? null
                      : (value) => setState(() => _enabled = value),
                ),
                if (widget.slot != null)
                  const Text(
                    'Para cambiar las horas, crea un horario nuevo y desactiva este. Las reservas existentes conservan su programación.',
                    style: TextStyle(fontSize: 12),
                  ),
                if (_error != null)
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                if (!widget.canEdit())
                  const Text('Ya no tienes permisos de administrador.'),
                if (_saving) const LinearProgressIndicator(),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: _saving || !widget.canEdit() ? null : _save,
            child: const Text('Guardar'),
          ),
        ],
      ),
    ),
  );
}
