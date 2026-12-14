import '../models/home_data.dart';

/// Fuente local de demostración, reemplazable por un servicio en el futuro.
/// No lee ni almacena credenciales y no realiza solicitudes de red.
abstract final class HomeDemoData {
  static const dashboard = HomeData(
    name: 'Alex',
    location: 'Cusco, Perú',
    points: 350,
    weeklyPoints: 45,
    rewardTarget: 500,
    level: 'Sembrador Activo',
    reward: 'Arbolito Nativo',
    avoidedKilograms: '1,240',
    tipTitle: 'Limpia y seca tus envases antes de reciclarlos',
    tipDescription: 'Evita la contaminación de otros materiales y facilita la noble labor de los recicladores en los barrios cusqueños',
    tipSource: 'Tip de la Gerencia Ambiental Cusco',
  );

  static const shortcuts = [
    HomeShortcut(HomeModule.ecopoints, 'Encuentra lugares para reciclar'),
    HomeShortcut(HomeModule.guide, 'Aprende a clasificar tus residuos'),
    HomeShortcut(HomeModule.collection, 'Solicita el recojo selectivo'),
    HomeShortcut(HomeModule.rewards, 'Canjea tus puntos acumulados'),
  ];
}
