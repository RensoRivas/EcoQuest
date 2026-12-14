import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/collection.dart';
import 'collection_demo_data.dart';
import 'local_store.dart';
import 'prototype_session.dart';

class CollectionRepository extends ChangeNotifier {
  CollectionRepository({
    required this.session,
    required this.store,
    DateTime Function()? now,
  }) : now = now ?? collectionNow;
  final PrototypeSession session;
  final LocalStore store;
  final DateTime Function() now;
  static const storageKey = 'ecoquest_collection_v1';
  List<CollectionSlot> _slots = [];
  List<CollectionRequest> _requests = [];
  int _sequence = 1;
  Map<CollectionMaterial, double> _rates = {
    for (final material in CollectionMaterial.values)
      material: material.pointsPerKg.toDouble(),
  };
  double pointsPerKg(CollectionMaterial material) => _rates[material]!;
  bool _loaded = false;
  Future<void>? _loading;
  Future<void> _pending = Future.value();
  List<CollectionSlot> get slots => List.unmodifiable(_slots);

  Future<void> load() {
    if (_loaded) return Future.value();
    return _loading ??= _load().whenComplete(() => _loading = null);
  }

  Future<void> _load() async {
    final raw = await store.read(storageKey);
    var slots = CollectionDemoData.slots(now());
    var requests = <CollectionRequest>[];
    var sequence = 1;
    var rates = {..._rates};
    if (raw != null) {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      if (json['version'] != 1) {
        throw const FormatException('Versión de agenda no compatible.');
      }
      slots = (json['slots'] as List)
          .map((s) => CollectionSlot.fromJson(s as Map<String, dynamic>))
          .toList();
      requests = (json['requests'] as List)
          .map((r) => CollectionRequest.fromJson(r as Map<String, dynamic>))
          .toList();
      sequence = json['sequence'] as int;
      final savedRates = json['rates'] as Map<String, dynamic>?;
      if (savedRates != null) {
        rates = {
          for (final material in CollectionMaterial.values)
            material: (savedRates[material.name] as num).toDouble(),
        };
      }
    }
    _validateRates(rates);
    _validate(slots, requests, sequence);
    _slots = slots;
    _requests = requests;
    _sequence = sequence;
    _rates = rates;
    _loaded = true;
    notifyListeners();
  }

  List<CollectionRequest> visibleRequests({bool asCitizen = false}) {
    final user = session.user;
    if (user == null) return [];
    final items = _requests
        .where((r) => (session.isAdmin && !asCitizen) || r.ownerId == user.id)
        .toList();
    items.sort((a, b) {
      final result = b.createdAt.compareTo(a.createdAt);
      return result == 0 ? b.id.compareTo(a.id) : result;
    });
    return List.unmodifiable(items);
  }

  CollectionRequest? find(String id, {bool asCitizen = false}) =>
      visibleRequests(asCitizen: asCitizen)
          .where((r) => r.id == id)
          .firstOrNull;
  int reserved(String slotId) => _requests
      .where(
        (r) => r.slot.id == slotId && r.status != CollectionStatus.cancelled,
      )
      .length;
  int remaining(CollectionSlot slot) =>
      (slot.capacity - reserved(slot.id)).clamp(0, slot.capacity);
  bool available(CollectionSlot slot) =>
      slot.enabled && slot.startsAt.isAfter(now()) && remaining(slot) > 0;

  Future<T> _transaction<T>(
    Future<T> Function(String ownerId) action, {
    bool admin = false,
    bool Function()? editingAllowed,
  }) {
    final userId = session.user?.id;
    final operation = _pending.then((_) async {
      void authorize() {
        if (userId == null ||
            session.user?.id != userId ||
            (admin && !session.isAdmin) ||
            (editingAllowed != null && !editingAllowed())) {
          throw StateError('Tu sesión no permite realizar esta operación.');
        }
      }

      authorize();
      await load();
      authorize();
      return action(userId!);
    });
    _pending = operation.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return operation;
  }

  Future<void> _persist(
    List<CollectionSlot> slots,
    List<CollectionRequest> requests,
    int sequence, {
    Map<CollectionMaterial, double>? rates,
  }) async {
    final nextRates = rates ?? _rates;
    _validateRates(nextRates);
    _validate(slots, requests, sequence);
    await store.write(
      storageKey,
      jsonEncode({
        'version': 1,
        'sequence': sequence,
        'slots': slots.map((s) => s.toJson()).toList(),
        'requests': requests.map((r) => r.toJson()).toList(),
        'rates': {
          for (final entry in nextRates.entries) entry.key.name: entry.value,
        },
      }),
    );
    _slots = slots;
    _requests = requests;
    _sequence = sequence;
    _rates = Map.unmodifiable(nextRates);
    notifyListeners();
  }

  Future<CollectionRequest> create({
    required CollectionMaterial material,
    required String address,
    required String slotId,
    double? latitude,
    double? longitude,
  }) => _transaction((ownerId) async {
    final cleanAddress = address.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (cleanAddress.length < 5 || cleanAddress.length > 300) {
      throw StateError(
        'Ingresa una dirección de entre 5 y 300 caracteres o utiliza tu ubicación.',
      );
    }
    if ((latitude == null) != (longitude == null) ||
        (latitude != null && (!latitude.isFinite || latitude.abs() > 90)) ||
        (longitude != null && (!longitude.isFinite || longitude.abs() > 180))) {
      throw StateError('La ubicación no es válida.');
    }
    final slot = _slots.where((s) => s.id == slotId).firstOrNull;
    if (slot == null || !available(slot)) {
      throw StateError(
        'El horario ya no tiene cupos o no está disponible. Elige otro.',
      );
    }
    final duplicate = _requests.any(
      (r) =>
          r.ownerId == ownerId &&
          r.material == material &&
          r.address.toLowerCase() == cleanAddress.toLowerCase() &&
          collectionDateKey(r.slot.date) == collectionDateKey(slot.date) &&
          r.status != CollectionStatus.cancelled,
    );
    if (duplicate) {
      throw StateError(
        'Ya existe una solicitud de este material y dirección para esa fecha. Consulta Mis solicitudes.',
      );
    }
    final request = CollectionRequest(
      id: 'REC-${_sequence.toString().padLeft(6, '0')}',
      ownerId: ownerId,
      ownerName: session.user!.name,
      material: material,
      address: cleanAddress,
      slot: slot,
      createdAt: now(),
      status: CollectionStatus.pending,
      latitude: latitude,
      longitude: longitude,
    );
    await _persist([..._slots], [..._requests, request], _sequence + 1);
    return request;
  });

  Future<void> changeStatus(
    String id,
    CollectionStatus next, {
    String? cancellationReason,
    required bool Function() editingAllowed,
  }) => _transaction(
    (_) async {
      final current = _requests.where((r) => r.id == id).firstOrNull;
      if (current == null) {
        throw StateError('La solicitud ya no existe.');
      }
      final allowed = switch (current.status) {
        CollectionStatus.pending => [
          CollectionStatus.confirmed,
          CollectionStatus.cancelled,
        ],
        CollectionStatus.confirmed => [
          CollectionStatus.onTheWay,
          CollectionStatus.cancelled,
        ],
        CollectionStatus.onTheWay => [CollectionStatus.cancelled],
        CollectionStatus.completed ||
        CollectionStatus.cancelled => <CollectionStatus>[],
      };
      if (!allowed.contains(next)) {
        throw StateError('Ese cambio de estado no está permitido.');
      }
      final reason = cancellationReason?.trim();
      if (next == CollectionStatus.cancelled &&
          (reason == null || reason.isEmpty || reason.length > 1000)) {
        throw StateError(
          'Indica un motivo de cancelación de hasta 1000 caracteres.',
        );
      }
      final changed = current.withStatus(next, reason: reason);
      await _persist(
        [..._slots],
        [for (final request in _requests) request.id == id ? changed : request],
        _sequence,
      );
    },
    admin: true,
    editingAllowed: editingAllowed,
  );

  /// Peso, validación y EcoPuntos se guardan juntos, una sola vez por solicitud.
  Future<void> complete(
    String id,
    double weightKg, {
    required bool Function() editingAllowed,
  }) => _transaction(
    (_) async {
      final current = _requests.where((r) => r.id == id).firstOrNull;
      if (current == null ||
          current.status != CollectionStatus.onTheWay ||
          current.awardedPoints != null) {
        throw StateError(
          'Solo se puede validar una recolección en camino y una sola vez.',
        );
      }
      if (!weightKg.isFinite || weightKg <= 0 || weightKg > 10000) {
        throw StateError(
          'Ingresa un peso válido mayor que 0 y hasta 10 000 kg.',
        );
      }
      if (current.slot.startsAt.isAfter(now())) {
        throw StateError(
          'La recolección solo puede validarse desde su fecha y horario programados.',
        );
      }
      final rate = pointsPerKg(current.material);
      final points = (weightKg * rate).round();
      final changed = current.withStatus(
        CollectionStatus.completed,
        weight: weightKg,
        points: points,
        validationDate: now(),
        rate: rate,
      );
      await _persist(
        [..._slots],
        [for (final request in _requests) request.id == id ? changed : request],
        _sequence,
      );
    },
    admin: true,
    editingAllowed: editingAllowed,
  );

  Future<void> saveSlot(
    CollectionSlot slot, {
    String? editingId,
    required bool Function() editingAllowed,
  }) => _transaction(
    (_) async {
      if (!slot.startsAt.isAfter(now())) {
        throw StateError('Configura un horario futuro.');
      }
      _validateSlot(slot);
      if (editingId != null && editingId != slot.id) {
        throw StateError(
          'Para cambiar fecha, sector u horas, crea un horario nuevo.',
        );
      }
      final existing = _slots.where((s) => s.id == slot.id).firstOrNull;
      if (editingId == null && existing != null) {
        throw StateError('Este horario ya existe. Edítalo desde la agenda.');
      }
      if (editingId != null && existing == null) {
        throw StateError('El horario ya no existe.');
      }
      if (slot.capacity < reserved(slot.id)) {
        throw StateError(
          'Los cupos no pueden ser menores que las reservas existentes.',
        );
      }
      final overlap = _slots.any(
        (s) =>
            s.id != slot.id &&
            s.enabled &&
            slot.enabled &&
            s.sector == slot.sector &&
            collectionDateKey(s.date) == collectionDateKey(slot.date) &&
            s.startMinute < slot.endMinute &&
            slot.startMinute < s.endMinute,
      );
      if (overlap) {
        throw StateError('El horario se superpone con otro del mismo sector.');
      }
      await _persist(
        existing == null
            ? [..._slots, slot]
            : [for (final s in _slots) s.id == slot.id ? slot : s],
        [..._requests],
        _sequence,
      );
    },
    admin: true,
    editingAllowed: editingAllowed,
  );

  Future<void> updateRates(
    Map<CollectionMaterial, double> rates, {
    required bool Function() editingAllowed,
  }) {
    final snapshot = Map<CollectionMaterial, double>.of(rates);
    return _transaction(
      (_) => _persist([..._slots], [..._requests], _sequence, rates: snapshot),
      admin: true,
      editingAllowed: editingAllowed,
    );
  }

  static void _validateRates(Map<CollectionMaterial, double> rates) {
    if (rates.length != CollectionMaterial.values.length ||
        CollectionMaterial.values.any(
          (m) =>
              rates[m] == null ||
              !rates[m]!.isFinite ||
              rates[m]! < 0 ||
              rates[m]! > 10000,
        )) {
      throw const FormatException(
        'Configura una tarifa entre 0 y 10 000 EcoPuntos/kg por material.',
      );
    }
  }

  static void _validateSlot(CollectionSlot slot) {
    if (!collectionSectors.contains(slot.sector) ||
        slot.startMinute < 0 ||
        slot.endMinute > 1440 ||
        slot.startMinute >= slot.endMinute ||
        slot.capacity < 0 ||
        slot.capacity > 1000 ||
        slot.id !=
            CollectionSlot.identifier(
              slot.date,
              slot.sector,
              slot.startMinute,
              slot.endMinute,
            )) {
      throw const FormatException('Horario no válido.');
    }
  }

  static void _validate(
    List<CollectionSlot> slots,
    List<CollectionRequest> requests,
    int sequence,
  ) {
    if (sequence < 1 ||
        slots.map((s) => s.id).toSet().length != slots.length ||
        requests.map((r) => r.id).toSet().length != requests.length) {
      throw const FormatException(
        'La agenda contiene datos duplicados o inválidos.',
      );
    }
    for (final slot in slots) {
      _validateSlot(slot);
      final used = requests
          .where(
            (r) =>
                r.slot.id == slot.id && r.status != CollectionStatus.cancelled,
          )
          .length;
      if (used > slot.capacity) {
        throw const FormatException('La agenda supera los cupos configurados.');
      }
    }
    for (final request in requests) {
      _validateSlot(request.slot);
      final number = int.tryParse(request.id.replaceFirst('REC-', ''));
      if (!request.id.startsWith('REC-') ||
          number == null ||
          number < 1 ||
          number >= sequence ||
          request.ownerId.isEmpty ||
          request.address.trim().length < 5 ||
          !slots.any((s) => s.id == request.slot.id)) {
        throw const FormatException('Solicitud no válida.');
      }
      if (request.status == CollectionStatus.cancelled &&
          (request.cancellationReason?.trim().isEmpty ?? true)) {
        throw const FormatException('Falta el motivo de cancelación.');
      }
      if (request.status == CollectionStatus.completed) {
        if (!request.validated ||
            !request.weightKg!.isFinite ||
            request.weightKg! <= 0 ||
            request.weightKg! > 10000 ||
            request.validatedRate == null ||
            !request.validatedRate!.isFinite ||
            request.validatedRate! < 0 ||
            request.validatedRate! > 10000 ||
            request.awardedPoints !=
                (request.weightKg! * request.validatedRate!).round()) {
          throw const FormatException('Validación de EcoPuntos no válida.');
        }
      } else if (request.awardedPoints != null ||
          request.weightKg != null ||
          request.validatedAt != null ||
          request.validatedRate != null) {
        throw const FormatException(
          'EcoPuntos asignados antes de validar la recolección.',
        );
      }
    }
  }
}
