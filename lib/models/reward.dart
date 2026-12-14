class Reward {
  const Reward({
    required this.id,
    required this.name,
    required this.description,
    required this.category,
    required this.cost,
    required this.stock,
    required this.photoPath,
    this.active = true,
    this.revision = 0,
    this.demonstrative = true,
  });
  final String id;
  final String name;
  final String description;
  final String category;
  final int cost;
  final int stock;
  final String photoPath;
  final bool active;
  final int revision;
  final bool demonstrative;
  Reward copyWith({
    String? id,
    String? name,
    String? description,
    String? category,
    int? cost,
    int? stock,
    String? photoPath,
    bool? active,
    int? revision,
  }) => Reward(
    id: id ?? this.id,
    name: name ?? this.name,
    description: description ?? this.description,
    category: category ?? this.category,
    cost: cost ?? this.cost,
    stock: stock ?? this.stock,
    photoPath: photoPath ?? this.photoPath,
    active: active ?? this.active,
    revision: revision ?? this.revision,
    demonstrative: demonstrative,
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'description': description,
    'category': category,
    'cost': cost,
    'stock': stock,
    'photoPath': photoPath,
    'active': active,
    'revision': revision,
    'demonstrative': demonstrative,
  };
  factory Reward.fromJson(Map<String, dynamic> json) => Reward(
    id: json['id'] as String,
    name: json['name'] as String,
    description: json['description'] as String,
    category: json['category'] as String,
    cost: json['cost'] as int,
    stock: json['stock'] as int,
    photoPath: json['photoPath'] as String,
    active: json['active'] as bool,
    revision: json['revision'] as int? ?? 0,
    demonstrative: json['demonstrative'] as bool? ?? true,
  );
}

class RewardsRouteArguments {
  const RewardsRouteArguments({this.citizenPreview = false});
  final bool citizenPreview;
}
