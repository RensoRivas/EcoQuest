import '../models/reward.dart';

/// Productos y existencias iniciales del prototipo. Las ediciones se guardan localmente.
abstract final class RewardsDemoData {
  static const rewards = [
    Reward(
      id: 'reward-bag',
      name: 'Bolsa reutilizable',
      description: 'Algodón orgánico para tus compras de cada día.',
      category: 'Accesorios sostenibles',
      cost: 100,
      stock: 15,
      photoPath: 'assets/images/rewards/reusable_bag.jpg',
    ),
    Reward(
      id: 'reward-bottle',
      name: 'Botella reutilizable',
      description: 'Acero inoxidable térmico de 500 ml.',
      category: 'Accesorios sostenibles',
      cost: 250,
      stock: 8,
      photoPath: 'assets/images/rewards/reusable_bottle.jpg',
    ),
    Reward(
      id: 'reward-kit',
      name: 'Kit de reciclaje',
      description: 'Tres contenedores domésticos para separar mejor.',
      category: 'Reciclaje en casa',
      cost: 500,
      stock: 5,
      photoPath: 'assets/images/rewards/recycling_kit.jpg',
    ),
    Reward(
      id: 'reward-plant',
      name: 'Planta ornamental',
      description: 'Suculenta andina para dar vida a tu espacio.',
      category: 'Naturaleza',
      cost: 150,
      stock: 0,
      photoPath: 'assets/images/rewards/ornamental_plant.jpg',
    ),
  ];
}
