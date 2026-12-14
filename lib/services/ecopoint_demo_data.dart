import '../models/ecopoint.dart';

abstract final class EcopointDemoData {
  static final points = [
    Ecopoint(
      id: 'demo-san-pedro',
      name: 'Ecopunto San Pedro (simulado)',
      address: 'Zona del mercado de San Pedro, Cusco (referencia simulada)',
      latitude: -13.5224,
      longitude: -71.9840,
      acceptedMaterials: {
        RecyclingMaterial.plastic,
        RecyclingMaterial.paper,
        RecyclingMaterial.glass,
      },
      openingHours: 'Lunes a sábado, 8:00 a 17:00 (simulado)',
      dailyOpeningHours: {
        1: '8:00 a 17:00',
        2: '8:00 a 17:00',
        3: '8:00 a 17:00',
        4: '8:00 a 17:00',
        5: '8:00 a 17:00',
        6: '8:00 a 17:00',
        7: 'Cerrado',
      },
      ecoPointsPerKg: {
        RecyclingMaterial.plastic: 20,
        RecyclingMaterial.paper: 10,
        RecyclingMaterial.glass: 15,
      },
      recommendations: [
        'Separa los materiales antes de la visita.',
        'Consulta las condiciones de recepción antes de acudir.',
      ],
      description: 'Punto demostrativo. No representa un servicio de reciclaje verificado.',
      isActive: true,
      createdAt: DateTime.utc(2026, 12, 1),
      isDemonstrative: true,
    ),
    Ecopoint(
      id: 'demo-wanchaq',
      name: 'Ecopunto Wanchaq (simulado)',
      address: 'Zona de Wanchaq, Cusco (referencia simulada)',
      latitude: -13.5292,
      longitude: -71.9665,
      acceptedMaterials: {RecyclingMaterial.plastic, RecyclingMaterial.metal},
      openingHours: 'Lunes a viernes, 9:00 a 16:00 (simulado)',
      description: 'Datos ficticios exclusivos para explorar el prototipo.',
      isActive: true,
      createdAt: DateTime.utc(2026, 12, 1),
      isDemonstrative: true,
    ),
    Ecopoint(
      id: 'demo-san-blas',
      name: 'Ecopunto San Blas (simulado)',
      address: 'Zona de San Blas, Cusco (referencia simulada)',
      latitude: -13.5146,
      longitude: -71.9740,
      acceptedMaterials: {RecyclingMaterial.organic, RecyclingMaterial.paper},
      openingHours: 'Sin atención por el momento (simulado)',
      description:
          'Ejemplo de ecopunto inactivo; no representa un servicio real.',
      isActive: false,
      createdAt: DateTime.utc(2026, 12, 1),
      isDemonstrative: true,
    ),
  ];
}
