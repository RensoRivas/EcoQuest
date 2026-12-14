import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/collection.dart';
import '../models/eco_points.dart';
import '../models/reward.dart';
import 'rewards_demo_data.dart';
import 'collection_repository.dart';
import 'local_store.dart';
import 'prototype_session.dart';

/// Proyecta créditos desde su fuente persistente; nunca los copia ni re-acredita.
class EcoPointsRepository extends ChangeNotifier {
  EcoPointsRepository({
    required this.session,
    required this.store,
    required this.collection,
  }) {
    collection.addListener(_changed);
    session.addListener(_changed);
  }
  final PrototypeSession session;
  final LocalStore store;
  final CollectionRepository collection;
  static const storageKey = 'ecoquest_points_v1';
  EcoPointsSettings _settings = EcoPointsSettings.defaults;
  EcoPointsSettings get settings => _settings;
  List<PointsRedemption> _redemptions = [];
  List<Reward> _rewards = RewardsDemoData.rewards;
  int _rewardSequence = 1;
  int _redemptionSequence = 1;
  bool _loaded = false;
  bool get isLoaded => _loaded;
  Future<void>? _loading;
  Future<void> _pending = Future.value();
  void _changed() => notifyListeners();
  @override
  void dispose() {
    collection.removeListener(_changed);
    session.removeListener(_changed);
    super.dispose();
  }

  Future<void> load() {
    if (_loaded) {
      try {
        _accountTotals(_redemptions);
        return Future.value();
      } catch (error, stack) {
        return Future.error(error, stack);
      }
    }
    return _loading ??= _load().whenComplete(() => _loading = null);
  }

  Future<void> _load() async {
    await collection.load();
    final raw = await store.read(storageKey);
    var settings = EcoPointsSettings.defaults;
    var redemptions = <PointsRedemption>[];
    var rewards = List<Reward>.of(RewardsDemoData.rewards);
    var rewardSequence = 1;
    var redemptionSequence = 1;
    if (raw != null) {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      if (json['version'] != 1) {
        throw const FormatException('Versión de EcoPuntos no compatible.');
      }
      settings = EcoPointsSettings.fromJson(
        json['settings'] as Map<String, dynamic>,
      );
      redemptions = (json['redemptions'] as List)
          .map((r) => PointsRedemption.fromJson(r as Map<String, dynamic>))
          .toList();
      if (json['rewards'] != null) {
        rewards = (json['rewards'] as List)
            .map((r) => Reward.fromJson(r as Map<String, dynamic>))
            .toList();
      }
      rewardSequence = json['rewardSequence'] as int? ?? 1;
      redemptionSequence = json['redemptionSequence'] as int? ?? 1;
    }
    _validateSettings(settings);
    if (redemptions.map((r) => r.id).toSet().length != redemptions.length ||
        redemptions.any(
          (r) =>
              r.id.isEmpty ||
              r.ownerId.isEmpty ||
              r.title.isEmpty ||
              r.points <= 0,
        )) {
      throw const FormatException('Historial de canjes inválido.');
    }
    _validateCatalog(rewards, redemptions);
    _accountTotals(redemptions);
    _settings = settings;
    _redemptions = List.unmodifiable(redemptions);
    _rewards = List.unmodifiable(rewards);
    _rewardSequence = _sequenceAfter(
      rewards.map((r) => r.id),
      'RWD-',
      rewardSequence,
    );
    _redemptionSequence = _sequenceAfter(
      redemptions.map((r) => r.id),
      'CAN-',
      redemptionSequence,
    );
    _loaded = true;
    notifyListeners();
  }

  List<CollectionRequest> activities({bool allCitizens = false}) =>
      collection.visibleRequests(asCitizen: !allCitizens);
  List<Reward> rewards({bool asCitizen = false}) => session.user == null
      ? []
      : List.unmodifiable(
          _rewards.where((r) => (session.isAdmin && !asCitizen) || r.active),
        );
  List<PointsRedemption> redemptions({bool allCitizens = false}) {
    if (session.user == null) return [];
    final items =
        _redemptions
            .where(
              (r) =>
                  (session.isAdmin && allCitizens) ||
                  r.ownerId == session.user!.id,
            )
            .toList()
          ..sort((a, b) {
            final order = b.date.compareTo(a.date);
            return order == 0 ? b.id.compareTo(a.id) : order;
          });
    return List.unmodifiable(items);
  }

  List<EcoPointsMovement> movements({bool allCitizens = false}) {
    final user = session.user;
    if (user == null) return [];
    final movements = [
      for (final request in activities(allCitizens: allCitizens))
        if (request.validated)
          EcoPointsMovement(
            id: 'collection:${request.id}',
            ownerId: request.ownerId,
            title: 'Reciclaje de ${request.material.label.toLowerCase()}',
            date: request.validatedAt!,
            points: request.awardedPoints!,
            request: request,
          ),
      for (final redemption in _redemptions)
        if ((session.isAdmin && allCitizens) || redemption.ownerId == user.id)
          EcoPointsMovement(
            id: 'redemption:${redemption.id}',
            ownerId: redemption.ownerId,
            title: redemption.title,
            date: redemption.date,
            points: -redemption.points,
            redemption: redemption,
          ),
    ];
    movements.sort((a, b) {
      final result = b.date.compareTo(a.date);
      return result == 0 ? b.id.compareTo(a.id) : result;
    });
    return List.unmodifiable(movements);
  }

  EcoPointsSummary get summary {
    final requests = activities();
    final validated = requests.where((r) => r.validated).toList();
    final totals = _accountTotals(_redemptions);
    final historical = totals.historical;
    final redeemed = totals.redeemed;
    final level = _settings.levels.lastWhere(
      (l) => historical >= l.minimumPoints,
    );
    final next = _settings.levels
        .where((l) => l.minimumPoints > historical)
        .firstOrNull;
    final since = collection.now().subtract(const Duration(days: 7));
    return EcoPointsSummary(
      historical: historical,
      redeemed: redeemed,
      validatedActivities: validated.length,
      inProcess: requests
          .where(
            (r) => [
              CollectionStatus.pending,
              CollectionStatus.confirmed,
              CollectionStatus.onTheWay,
            ].contains(r.status),
          )
          .length,
      weeklyPoints: validated
          .where((r) => !r.validatedAt!.isBefore(since))
          .fold(0, (sum, r) => sum + r.awardedPoints!),
      weightKg: validated.fold(0.0, (sum, r) => sum + r.weightKg!),
      level: level,
      nextLevel: next,
    );
  }

  ({int historical, int redeemed}) _accountTotals(
    List<PointsRedemption> redemptions,
  ) {
    final historical = collection
        .visibleRequests(asCitizen: true)
        .where((r) => r.validated)
        .fold(0, (sum, r) => sum + r.awardedPoints!);
    final redeemed = redemptions
        .where((r) => r.ownerId == session.user?.id)
        .fold(0, (sum, r) => sum + r.points);
    if (redeemed > historical) {
      throw const FormatException('Los canjes superan los puntos verificados.');
    }
    return (historical: historical, redeemed: redeemed);
  }

  Future<T> _enqueue<T>(
    Future<T> Function(String userId) action, {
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

  /// Una sola escritura conserva stock, débitos y comprobantes consistentemente.
  Future<void> _commit({
    EcoPointsSettings? settings,
    List<Reward>? rewards,
    List<PointsRedemption>? redemptions,
    int? rewardSequence,
    int? redemptionSequence,
  }) async {
    final nextSettings = settings ?? _settings;
    final nextRewards = rewards ?? _rewards;
    final nextRedemptions = redemptions ?? _redemptions;
    _validateSettings(nextSettings);
    _validateCatalog(nextRewards, nextRedemptions);
    await store.write(
      storageKey,
      jsonEncode({
        'version': 1,
        'settings': nextSettings.toJson(),
        'rewards': nextRewards.map((r) => r.toJson()).toList(),
        'redemptions': nextRedemptions.map((r) => r.toJson()).toList(),
        'rewardSequence': rewardSequence ?? _rewardSequence,
        'redemptionSequence': redemptionSequence ?? _redemptionSequence,
      }),
    );
    _settings = nextSettings;
    _rewards = List.unmodifiable(nextRewards);
    _redemptions = List.unmodifiable(nextRedemptions);
    _rewardSequence = rewardSequence ?? _rewardSequence;
    _redemptionSequence = redemptionSequence ?? _redemptionSequence;
    notifyListeners();
  }

  Future<void> updateSettings(
    EcoPointsSettings Function(EcoPointsSettings) change, {
    required bool Function() editingAllowed,
  }) => _enqueue(
    (_) => _commit(settings: change(_settings)),
    admin: true,
    editingAllowed: editingAllowed,
  );

  Future<Reward> saveReward(
    Reward draft, {
    required bool Function() editingAllowed,
    int? expectedRevision,
  }) => _enqueue(
    (_) async {
      final existing = _rewards.where((r) => r.id == draft.id).firstOrNull;
      final creating = draft.id.isEmpty;
      if (!creating &&
          (existing == null ||
              expectedRevision == null ||
              existing.revision != expectedRevision)) {
        throw StateError(
          'La recompensa cambió mientras editabas. Cancela y vuelve a abrirla para consultar el stock actualizado.',
        );
      }
      final next = draft.copyWith(
        id: creating
            ? 'RWD-${_rewardSequence.toString().padLeft(6, '0')}'
            : existing!.id,
        revision: creating ? 0 : existing!.revision + 1,
      );
      _validateReward(next);
      await _commit(
        rewards: creating
            ? [..._rewards, next]
            : [for (final r in _rewards) r.id == next.id ? next : r],
        rewardSequence: creating ? _rewardSequence + 1 : _rewardSequence,
      );
      return next;
    },
    admin: true,
    editingAllowed: editingAllowed,
  );

  Future<PointsRedemption> redeem({
    required String rewardId,
    required int expectedCost,
    required String operationId,
  }) => _enqueue((userId) async {
    if (operationId.trim().isEmpty || operationId.length > 200) {
      throw StateError('La operación de canje no es válida.');
    }
    final previous = _redemptions
        .where((r) => r.operationId == operationId)
        .firstOrNull;
    if (previous != null) {
      if (previous.ownerId != userId || previous.rewardId != rewardId) {
        throw StateError('Este identificador de operación ya está en uso.');
      }
      return previous;
    }
    final reward = _rewards.where((r) => r.id == rewardId).firstOrNull;
    if (reward == null || !reward.active) {
      throw StateError('Esta recompensa ya no está disponible.');
    }
    if (reward.cost != expectedCost) {
      throw StateError(
        'El costo cambió. Cierra el diálogo y revisa la recompensa antes de confirmar.',
      );
    }
    if (reward.stock < 1) {
      throw StateError(
        'La recompensa se ha agotado. No se descontaron puntos.',
      );
    }
    if (summary.available < reward.cost) {
      throw StateError('No tienes EcoPuntos suficientes para este canje.');
    }
    final receipt = PointsRedemption(
      id: 'CAN-${_redemptionSequence.toString().padLeft(6, '0')}',
      ownerId: userId,
      ownerName: session.user!.name,
      title: reward.name,
      points: reward.cost,
      date: collection.now(),
      rewardId: reward.id,
      operationId: operationId,
      photoPath: reward.photoPath,
    );
    await _commit(
      rewards: [
        for (final r in _rewards)
          r.id == reward.id
              ? r.copyWith(stock: r.stock - 1, revision: r.revision + 1)
              : r,
      ],
      redemptions: [..._redemptions, receipt],
      redemptionSequence: _redemptionSequence + 1,
    );
    return receipt;
  });

  Future<void> confirmDelivery(
    String id, {
    required bool Function() editingAllowed,
  }) => _enqueue(
    (_) async {
      final receipt = _redemptions.where((r) => r.id == id).firstOrNull;
      if (receipt == null) {
        throw StateError('El canje ya no existe.');
      }
      if (receipt.delivered) return;
      await _commit(
        redemptions: [
          for (final r in _redemptions)
            r.id == id ? r.markDelivered(collection.now()) : r,
        ],
      );
    },
    admin: true,
    editingAllowed: editingAllowed,
  );

  static int _sequenceAfter(Iterable<String> codes, String prefix, int saved) {
    var next = saved < 1 ? 1 : saved;
    for (final code in codes) {
      if (!code.startsWith(prefix)) continue;
      final value = int.tryParse(code.substring(prefix.length));
      if (value != null && value >= next) next = value + 1;
    }
    return next;
  }

  static void _validateReward(Reward reward) {
    if (reward.id.isEmpty ||
        reward.name.trim().isEmpty ||
        reward.name.length > 120 ||
        reward.description.trim().isEmpty ||
        reward.description.length > 1000 ||
        reward.category.trim().isEmpty ||
        reward.category.length > 80 ||
        reward.photoPath.trim().isEmpty ||
        reward.cost < 1 ||
        reward.cost > 100000000 ||
        reward.stock < 0 ||
        reward.stock > 1000000 ||
        reward.revision < 0) {
      throw const FormatException(
        'Completa los datos, una fotografía y valores válidos de costo y stock.',
      );
    }
  }

  static void _validateCatalog(
    List<Reward> rewards,
    List<PointsRedemption> redemptions,
  ) {
    if (rewards.map((r) => r.id).toSet().length != rewards.length ||
        redemptions.map((r) => r.id).toSet().length != redemptions.length) {
      throw const FormatException(
        'Hay identificadores duplicados en recompensas o canjes.',
      );
    }
    final operations = redemptions
        .where((r) => r.operationId != null)
        .map((r) => r.operationId!)
        .toList();
    if (operations.toSet().length != operations.length ||
        redemptions.any(
          (r) =>
              r.id.isEmpty ||
              r.ownerId.isEmpty ||
              r.title.isEmpty ||
              r.points < 1 ||
              (r.rewardId != null &&
                  (r.operationId == null || r.operationId!.isEmpty)),
        )) {
      throw const FormatException('El historial de canjes no es válido.');
    }
    for (final reward in rewards) {
      _validateReward(reward);
    }
  }

  static void _validateSettings(EcoPointsSettings settings) {
    if (settings.motivation.trim().isEmpty ||
        settings.validationMessage.trim().isEmpty ||
        settings.steps.length != 3 ||
        settings.steps.any(
          (s) => s.title.trim().isEmpty || s.description.trim().isEmpty,
        ) ||
        settings.levels.isEmpty ||
        settings.levels.first.minimumPoints != 0) {
      throw const FormatException(
        'Completa el contenido y un nivel inicial de 0 puntos.',
      );
    }
    for (var i = 0; i < settings.levels.length; i++) {
      final level = settings.levels[i];
      if (level.name.trim().isEmpty ||
          level.minimumPoints < 0 ||
          level.minimumPoints > 100000000 ||
          (i > 0 &&
              level.minimumPoints <= settings.levels[i - 1].minimumPoints)) {
        throw const FormatException(
          'Los niveles deben tener umbrales únicos y ascendentes.',
        );
      }
    }
  }
}
