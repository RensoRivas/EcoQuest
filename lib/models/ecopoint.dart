enum RecyclingMaterial {
  plastic('Plástico'),
  paper('Papel y cartón'),
  glass('Vidrio'),
  metal('Metal'),
  organic('Orgánicos');

  const RecyclingMaterial(this.label);
  final String label;
}

class Ecopoint {
  Ecopoint({
    required this.id,
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
    required Set<RecyclingMaterial> acceptedMaterials,
    required this.openingHours,
    required this.description,
    required this.isActive,
    required this.createdAt,
    this.isDemonstrative = false,
    this.photoPath,
    Map<int, String> dailyOpeningHours = const {},
    Map<RecyclingMaterial, double> ecoPointsPerKg = const {},
    List<String> recommendations = const [],
  }) : acceptedMaterials = Set.unmodifiable(acceptedMaterials),
       dailyOpeningHours = Map.unmodifiable(dailyOpeningHours),
       ecoPointsPerKg = Map.unmodifiable(ecoPointsPerKg),
       recommendations = List.unmodifiable(recommendations);

  final String id;
  final String name;
  final String address;
  final double latitude;
  final double longitude;
  final Set<RecyclingMaterial> acceptedMaterials;
  final String openingHours;
  final String description;
  final bool isActive;
  final DateTime createdAt;
  final bool isDemonstrative;
  final String? photoPath;

  /// Días ISO: lunes = 1, domingo = 7. Ausencia significa no registrado.
  final Map<int, String> dailyOpeningHours;

  /// Valores demostrativos configurables. Consultarlos nunca otorga saldo.
  final Map<RecyclingMaterial, double> ecoPointsPerKg;
  final List<String> recommendations;

  Ecopoint copyWith({
    String? id,
    String? name,
    String? address,
    double? latitude,
    double? longitude,
    Set<RecyclingMaterial>? acceptedMaterials,
    String? openingHours,
    String? description,
    bool? isActive,
    String? photoPath,
    bool clearPhoto = false,
    Map<int, String>? dailyOpeningHours,
    Map<RecyclingMaterial, double>? ecoPointsPerKg,
    List<String>? recommendations,
  }) => Ecopoint(
    id: id ?? this.id,
    name: name ?? this.name,
    address: address ?? this.address,
    latitude: latitude ?? this.latitude,
    longitude: longitude ?? this.longitude,
    acceptedMaterials: acceptedMaterials ?? this.acceptedMaterials,
    openingHours: openingHours ?? this.openingHours,
    description: description ?? this.description,
    isActive: isActive ?? this.isActive,
    createdAt: createdAt,
    isDemonstrative: isDemonstrative,
    photoPath: clearPhoto ? null : photoPath ?? this.photoPath,
    dailyOpeningHours: dailyOpeningHours ?? this.dailyOpeningHours,
    ecoPointsPerKg: ecoPointsPerKg ?? this.ecoPointsPerKg,
    recommendations: recommendations ?? this.recommendations,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'address': address,
    'latitude': latitude,
    'longitude': longitude,
    'acceptedMaterials': acceptedMaterials.map((m) => m.name).toList(),
    'openingHours': openingHours,
    'description': description,
    'isActive': isActive,
    'createdAt': createdAt.toIso8601String(),
    'isDemonstrative': isDemonstrative,
    'photoPath': photoPath,
    'dailyOpeningHours': dailyOpeningHours.map(
      (day, hours) => MapEntry('$day', hours),
    ),
    'ecoPointsPerKg': ecoPointsPerKg.map(
      (material, points) => MapEntry(material.name, points),
    ),
    'recommendations': recommendations,
  };

  factory Ecopoint.fromJson(Map<String, dynamic> json) => Ecopoint(
    id: json['id'] as String,
    name: json['name'] as String,
    address: json['address'] as String,
    latitude: (json['latitude'] as num).toDouble(),
    longitude: (json['longitude'] as num).toDouble(),
    acceptedMaterials: (json['acceptedMaterials'] as List)
        .map((value) => RecyclingMaterial.values.byName(value as String))
        .toSet(),
    openingHours: json['openingHours'] as String,
    description: json['description'] as String,
    isActive: json['isActive'] as bool,
    createdAt: DateTime.parse(json['createdAt'] as String),
    isDemonstrative: json['isDemonstrative'] as bool? ?? false,
    photoPath: json['photoPath'] as String?,
    dailyOpeningHours:
        (json['dailyOpeningHours'] as Map<String, dynamic>? ?? {}).map(
          (day, hours) => MapEntry(int.parse(day), hours as String),
        ),
    ecoPointsPerKg: (json['ecoPointsPerKg'] as Map<String, dynamic>? ?? {}).map(
      (material, points) => MapEntry(
        RecyclingMaterial.values.byName(material),
        (points as num).toDouble(),
      ),
    ),
    recommendations: (json['recommendations'] as List? ?? []).cast<String>(),
  );
}
