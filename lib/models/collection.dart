enum CollectionMaterial {
  plastic('Plástico', 'Botellas y envases PET o PEAD, limpios y secos.', 10),
  paper(
    'Papel',
    'Hojas, periódicos y cuadernos sin plástico ni restos de comida.',
    6,
  ),
  cardboard('Cartón', 'Cajas y embalajes secos, desarmados y sin grasa.', 5),
  glass(
    'Vidrio',
    'Botellas y frascos vacíos. No incluyas espejos ni cerámica.',
    4,
  ),
  metal(
    'Metal',
    'Latas de aluminio y acero, vacías y sin residuos peligrosos.',
    12,
  );

  const CollectionMaterial(this.label, this.description, this.pointsPerKg);
  final String label;
  final String description;

  /// Tarifa demostrativa del prototipo, sin valor monetario.
  final int pointsPerKg;
}

enum CollectionStatus {
  pending('Pendiente de confirmación'),
  confirmed('Confirmada'),
  onTheWay('En camino'),
  completed('Completada'),
  cancelled('Cancelada');

  const CollectionStatus(this.label);
  final String label;
}

/// El calendario de este módulo utiliza la hora de Cusco (UTC-5).
DateTime collectionNow() {
  final lima = DateTime.now().toUtc().subtract(const Duration(hours: 5));
  return DateTime(
    lima.year,
    lima.month,
    lima.day,
    lima.hour,
    lima.minute,
    lima.second,
    lima.millisecond,
    lima.microsecond,
  );
}

DateTime collectionDay(DateTime date) =>
    DateTime(date.year, date.month, date.day);
String collectionDateKey(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
const collectionMonths = [
  'enero',
  'febrero',
  'marzo',
  'abril',
  'mayo',
  'junio',
  'julio',
  'agosto',
  'septiembre',
  'octubre',
  'noviembre',
  'diciembre',
];
String collectionDateLabel(DateTime date) =>
    '${date.day} de ${collectionMonths[date.month - 1]} de ${date.year}';
String collectionTimeLabel(int minute) =>
    '${(minute ~/ 60).toString().padLeft(2, '0')}:${(minute % 60).toString().padLeft(2, '0')}';
const collectionSectors = ['Cusco Centro', 'Wanchaq', 'San Sebastián'];

class CollectionSlot {
  const CollectionSlot({
    required this.id,
    required this.date,
    required this.sector,
    required this.startMinute,
    required this.endMinute,
    required this.capacity,
    this.enabled = true,
  });
  final String id;
  final DateTime date;
  final String sector;
  final int startMinute;
  final int endMinute;
  final int capacity;
  final bool enabled;
  DateTime get startsAt => DateTime(
    date.year,
    date.month,
    date.day,
    startMinute ~/ 60,
    startMinute % 60,
  );
  String get timeLabel =>
      '${collectionTimeLabel(startMinute)} – ${collectionTimeLabel(endMinute)}';
  static String identifier(DateTime date, String sector, int start, int end) =>
      '${collectionDateKey(date)}|$sector|$start|$end';
  Map<String, dynamic> toJson() => {
    'id': id,
    'date': collectionDateKey(date),
    'sector': sector,
    'start': startMinute,
    'end': endMinute,
    'capacity': capacity,
    'enabled': enabled,
  };
  factory CollectionSlot.fromJson(Map<String, dynamic> json) => CollectionSlot(
    id: json['id'] as String,
    date: DateTime.parse(json['date'] as String),
    sector: json['sector'] as String,
    startMinute: json['start'] as int,
    endMinute: json['end'] as int,
    capacity: json['capacity'] as int,
    enabled: json['enabled'] as bool,
  );
}

class CollectionRequest {
  const CollectionRequest({
    required this.id,
    required this.ownerId,
    required this.ownerName,
    required this.material,
    required this.address,
    required this.slot,
    required this.createdAt,
    required this.status,
    this.latitude,
    this.longitude,
    this.cancellationReason,
    this.weightKg,
    this.awardedPoints,
    this.validatedAt,
    this.validatedRate,
  });
  final String id;
  final String ownerId;
  final String ownerName;
  final CollectionMaterial material;
  final String address;

  /// Conserva la fecha, horario y sector originales aunque cambie la agenda.
  final CollectionSlot slot;
  final DateTime createdAt;
  final CollectionStatus status;
  final double? latitude;
  final double? longitude;
  final String? cancellationReason;
  final double? weightKg;
  final int? awardedPoints;
  final DateTime? validatedAt;

  /// Tarifa aplicada al validar; no cambia al editar tarifas futuras.
  final double? validatedRate;
  bool get validated =>
      status == CollectionStatus.completed &&
      validatedAt != null &&
      weightKg != null &&
      awardedPoints != null;
  CollectionRequest withStatus(
    CollectionStatus next, {
    String? reason,
    double? weight,
    int? points,
    DateTime? validationDate,
    double? rate,
  }) => CollectionRequest(
    id: id,
    ownerId: ownerId,
    ownerName: ownerName,
    material: material,
    address: address,
    slot: slot,
    createdAt: createdAt,
    status: next,
    latitude: latitude,
    longitude: longitude,
    cancellationReason: reason,
    weightKg: weight,
    awardedPoints: points,
    validatedAt: validationDate,
    validatedRate: rate,
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'ownerId': ownerId,
    'ownerName': ownerName,
    'material': material.name,
    'address': address,
    'slot': slot.toJson(),
    'createdAt': createdAt.toIso8601String(),
    'status': status.name,
    'latitude': latitude,
    'longitude': longitude,
    'cancellationReason': cancellationReason,
    'weightKg': weightKg,
    'awardedPoints': awardedPoints,
    'validatedAt': validatedAt?.toIso8601String(),
    'validatedRate': validatedRate,
  };
  factory CollectionRequest.fromJson(Map<String, dynamic> json) =>
      CollectionRequest(
        id: json['id'] as String,
        ownerId: json['ownerId'] as String,
        ownerName: json['ownerName'] as String,
        material: CollectionMaterial.values.byName(json['material'] as String),
        address: json['address'] as String,
        slot: CollectionSlot.fromJson(json['slot'] as Map<String, dynamic>),
        createdAt: DateTime.parse(json['createdAt'] as String),
        status: CollectionStatus.values.byName(json['status'] as String),
        latitude: (json['latitude'] as num?)?.toDouble(),
        longitude: (json['longitude'] as num?)?.toDouble(),
        cancellationReason: json['cancellationReason'] as String?,
        weightKg: (json['weightKg'] as num?)?.toDouble(),
        awardedPoints: json['awardedPoints'] as int?,
        validatedAt: json['validatedAt'] == null
            ? null
            : DateTime.parse(json['validatedAt'] as String),
        validatedRate:
            (json['validatedRate'] as num?)?.toDouble() ??
            (json['status'] == CollectionStatus.completed.name
                ? CollectionMaterial.values
                      .byName(json['material'] as String)
                      .pointsPerKg
                      .toDouble()
                : null),
      );
}
