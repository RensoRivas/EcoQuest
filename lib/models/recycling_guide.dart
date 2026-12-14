/// Materiales educativos independientes de los filtros de EcoPuntos.
enum GuideMaterial { plastic, paper, cardboard, glass, metal }

class GuideWaste {
  const GuideWaste({
    required this.name,
    required this.description,
    this.classification = '',
  });
  final String name;
  final String description;
  final String classification;

  Map<String, dynamic> toJson() => {
    'name': name,
    'description': description,
    'classification': classification,
  };
  factory GuideWaste.fromJson(Map<String, dynamic> json) => GuideWaste(
    name: json['name'] as String,
    description: json['description'] as String,
    classification: json['classification'] as String,
  );
}

class RecyclingGuide {
  const RecyclingGuide({
    required this.material,
    required this.name,
    required this.summary,
    required this.description,
    required this.accepted,
    required this.warnings,
  });
  final GuideMaterial material;
  final String name;
  final String summary;
  final String description;
  final List<GuideWaste> accepted;
  final List<String> warnings;

  RecyclingGuide copyWith({
    String? summary,
    String? description,
    List<GuideWaste>? accepted,
    List<String>? warnings,
  }) => RecyclingGuide(
    material: material,
    name: name,
    summary: summary ?? this.summary,
    description: description ?? this.description,
    accepted: List.unmodifiable(accepted ?? this.accepted),
    warnings: List.unmodifiable(warnings ?? this.warnings),
  );
  Map<String, dynamic> toJson() => {
    'material': material.name,
    'name': name,
    'summary': summary,
    'description': description,
    'accepted': accepted.map((w) => w.toJson()).toList(),
    'warnings': warnings,
  };
  factory RecyclingGuide.fromJson(Map<String, dynamic> json) => RecyclingGuide(
    material: GuideMaterial.values.byName(json['material'] as String),
    name: json['name'] as String,
    summary: json['summary'] as String,
    description: json['description'] as String,
    accepted: List.unmodifiable(
      (json['accepted'] as List).map(
        (w) => GuideWaste.fromJson(w as Map<String, dynamic>),
      ),
    ),
    warnings: List<String>.unmodifiable(json['warnings'] as List),
  );
}

class GuideDocument {
  const GuideDocument({
    required this.educationTitle,
    required this.educationDescription,
    required this.categories,
  });
  final String educationTitle;
  final String educationDescription;
  final List<RecyclingGuide> categories;

  GuideDocument copyWith({
    String? educationTitle,
    String? educationDescription,
    List<RecyclingGuide>? categories,
  }) => GuideDocument(
    educationTitle: educationTitle ?? this.educationTitle,
    educationDescription: educationDescription ?? this.educationDescription,
    categories: List.unmodifiable(categories ?? this.categories),
  );
  Map<String, dynamic> toJson() => {
    'version': 1,
    'educationTitle': educationTitle,
    'educationDescription': educationDescription,
    'categories': categories.map((c) => c.toJson()).toList(),
  };
  factory GuideDocument.fromJson(Map<String, dynamic> json) {
    if (json['version'] != 1) {
      throw const FormatException('Versión de guía no compatible.');
    }
    return GuideDocument(
      educationTitle: json['educationTitle'] as String,
      educationDescription: json['educationDescription'] as String,
      categories: List.unmodifiable(
        (json['categories'] as List).map(
          (c) => RecyclingGuide.fromJson(c as Map<String, dynamic>),
        ),
      ),
    );
  }
}
