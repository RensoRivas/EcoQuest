/// Datos de presentación del prototipo; no representan una cuenta real.
class HomeData {
  const HomeData({
    required this.name,
    required this.location,
    required this.points,
    required this.weeklyPoints,
    required this.rewardTarget,
    required this.level,
    required this.reward,
    required this.avoidedKilograms,
    required this.tipTitle,
    required this.tipDescription,
    required this.tipSource,
  });

  final String name;
  final String location;
  final int points;
  final int weeklyPoints;
  final int rewardTarget;
  final String level;
  final String reward;
  final String avoidedKilograms;
  final String tipTitle;
  final String tipDescription;
  final String tipSource;

  double get rewardProgress =>
      rewardTarget > 0 ? (points / rewardTarget).clamp(0.0, 1.0) : 0;
}

enum HomeModule {
  ecopoints('Ecopuntos'),
  guide('Guía de reciclaje'),
  collection('Recolección'),
  rewards('Recompensas'),
  profile('Perfil');

  const HomeModule(this.title);
  final String title;
}

class HomeShortcut {
  const HomeShortcut(this.module, this.description);

  final HomeModule module;
  final String description;
}

class HomeTabArguments {
  const HomeTabArguments(this.index);
  final int index;
}
