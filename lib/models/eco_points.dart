import 'collection.dart';

class GamificationLevel {
  const GamificationLevel({required this.name, required this.minimumPoints});
  final String name;
  final int minimumPoints;
  Map<String, dynamic> toJson() => {
    'name': name,
    'minimumPoints': minimumPoints,
  };
  factory GamificationLevel.fromJson(Map<String, dynamic> json) =>
      GamificationLevel(
        name: json['name'] as String,
        minimumPoints: json['minimumPoints'] as int,
      );
}

class PointsStep {
  const PointsStep(this.title, this.description);
  final String title;
  final String description;
  Map<String, dynamic> toJson() => {'title': title, 'description': description};
  factory PointsStep.fromJson(Map<String, dynamic> json) =>
      PointsStep(json['title'] as String, json['description'] as String);
}

class EcoPointsSettings {
  const EcoPointsSettings({
    required this.motivation,
    required this.validationMessage,
    required this.steps,
    required this.levels,
  });
  static const defaults = EcoPointsSettings(
    motivation: 'Cada residuo que recuperas suma para un Cusco más limpio. ¡Sigue creciendo!',
    validationMessage: 'Tus puntos se acreditan cuando el equipo verifica el material y su peso. Las actividades pendientes todavía no suman al saldo disponible.',
    steps: [
      PointsStep(
        'Recicla tus residuos',
        'Separa los materiales y solicita una recolección.',
      ),
      PointsStep(
        'Espera la verificación',
        'El equipo confirma el material y el peso real.',
      ),
      PointsStep(
        'Recibe tus puntos',
        'La actividad validada suma EcoPuntos a tu saldo.',
      ),
    ],
    levels: [
      GamificationLevel(name: 'Semilla Verde', minimumPoints: 0),
      GamificationLevel(name: 'Brote Sostenible', minimumPoints: 100),
      GamificationLevel(name: 'Guardián del Cusco', minimumPoints: 500),
    ],
  );
  final String motivation;
  final String validationMessage;
  final List<PointsStep> steps;
  final List<GamificationLevel> levels;
  EcoPointsSettings copyWith({
    String? motivation,
    String? validationMessage,
    List<PointsStep>? steps,
    List<GamificationLevel>? levels,
  }) => EcoPointsSettings(
    motivation: motivation ?? this.motivation,
    validationMessage: validationMessage ?? this.validationMessage,
    steps: List.unmodifiable(steps ?? this.steps),
    levels: List.unmodifiable(levels ?? this.levels),
  );
  Map<String, dynamic> toJson() => {
    'motivation': motivation,
    'validationMessage': validationMessage,
    'steps': steps.map((s) => s.toJson()).toList(),
    'levels': levels.map((l) => l.toJson()).toList(),
  };
  factory EcoPointsSettings.fromJson(Map<String, dynamic> json) =>
      EcoPointsSettings(
        motivation: json['motivation'] as String,
        validationMessage: json['validationMessage'] as String,
        steps: List.unmodifiable(
          (json['steps'] as List).map(
            (s) => PointsStep.fromJson(s as Map<String, dynamic>),
          ),
        ),
        levels: List.unmodifiable(
          (json['levels'] as List).map(
            (l) => GamificationLevel.fromJson(l as Map<String, dynamic>),
          ),
        ),
      );
}

/// Débito e información de entrega, guardados junto al stock del catálogo.
class PointsRedemption {
  const PointsRedemption({
    required this.id,
    required this.ownerId,
    required this.title,
    required this.points,
    required this.date,
    this.rewardId,
    this.operationId,
    this.ownerName = '',
    this.photoPath,
    this.deliveredAt,
  });
  final String id;
  final String ownerId;
  final String title;
  final int points;
  final DateTime date;
  final String? rewardId;
  final String? operationId;
  final String ownerName;
  final String? photoPath;
  final DateTime? deliveredAt;
  bool get delivered => deliveredAt != null;
  PointsRedemption markDelivered(DateTime when) => PointsRedemption(
    id: id,
    ownerId: ownerId,
    title: title,
    points: points,
    date: date,
    rewardId: rewardId,
    operationId: operationId,
    ownerName: ownerName,
    photoPath: photoPath,
    deliveredAt: when,
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'ownerId': ownerId,
    'title': title,
    'points': points,
    'date': date.toIso8601String(),
    'rewardId': rewardId,
    'operationId': operationId,
    'ownerName': ownerName,
    'photoPath': photoPath,
    'deliveredAt': deliveredAt?.toIso8601String(),
  };
  factory PointsRedemption.fromJson(Map<String, dynamic> json) =>
      PointsRedemption(
        id: json['id'] as String,
        ownerId: json['ownerId'] as String,
        title: json['title'] as String,
        points: json['points'] as int,
        date: DateTime.parse(json['date'] as String),
        rewardId: json['rewardId'] as String?,
        operationId: json['operationId'] as String?,
        ownerName: json['ownerName'] as String? ?? '',
        photoPath: json['photoPath'] as String?,
        deliveredAt: json['deliveredAt'] == null
            ? null
            : DateTime.parse(json['deliveredAt'] as String),
      );
}

class EcoPointsMovement {
  const EcoPointsMovement({
    required this.id,
    required this.ownerId,
    required this.title,
    required this.date,
    required this.points,
    this.request,
    this.redemption,
  });
  final String id;
  final String ownerId;
  final String title;
  final DateTime date;

  /// Positivo al acreditar; negativo al canjear.
  final int points;
  final CollectionRequest? request;
  final PointsRedemption? redemption;
}

class EcoPointsSummary {
  const EcoPointsSummary({
    required this.historical,
    required this.redeemed,
    required this.validatedActivities,
    required this.inProcess,
    required this.weeklyPoints,
    required this.weightKg,
    required this.level,
    required this.nextLevel,
  });
  final int historical;
  final int redeemed;
  int get available => historical - redeemed;
  final int validatedActivities;
  final int inProcess;
  final int weeklyPoints;
  final double weightKg;
  final GamificationLevel level;
  final GamificationLevel? nextLevel;
  double get progress => nextLevel == null
      ? 1
      : ((historical - level.minimumPoints) /
                (nextLevel!.minimumPoints - level.minimumPoints))
            .clamp(0.0, 1.0);
}

class PointsHistoryArguments {
  const PointsHistoryArguments({
    this.allCitizens = false,
    this.citizenPreview = false,
  });
  final bool allCitizens;
  final bool citizenPreview;
}
