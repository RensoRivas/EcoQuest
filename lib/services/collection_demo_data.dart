import '../models/collection.dart';

abstract final class CollectionDemoData {
  /// Agenda simulada inicial, generada a partir del día actual de Cusco.
  static List<CollectionSlot> slots(DateTime now) => [
    for (var offset = 1; offset <= 30; offset++)
      if (collectionDay(now).add(Duration(days: offset)).weekday !=
          DateTime.sunday)
        for (final sector in collectionSectors)
          for (final start in [9 * 60, 11 * 60, 15 * 60])
            CollectionSlot(
              id: CollectionSlot.identifier(
                collectionDay(now).add(Duration(days: offset)),
                sector,
                start,
                start + 120,
              ),
              date: collectionDay(now).add(Duration(days: offset)),
              sector: sector,
              startMinute: start,
              endMinute: start + 120,
              capacity: 5,
            ),
  ];
  static List<String> recommendations(CollectionMaterial material) => [
    switch (material) {
      CollectionMaterial.plastic =>
        'Vacía, enjuaga y seca los envases; compacta las botellas.',
      CollectionMaterial.paper =>
        'Retira espirales y plásticos; protege el papel de la humedad.',
      CollectionMaterial.cardboard =>
        'Desarma y aplana las cajas; separa las partes con grasa.',
      CollectionMaterial.glass => 'Retira tapas y corchos. No rompas los envases ni mezcles vidrio cortante.',
      CollectionMaterial.metal => 'Enjuaga las latas. No cortes, perfores ni incluyas aerosoles presurizados.',
    },
    'Separa el material en una bolsa o caja identificada.',
    'Ten tus residuos listos en la dirección y horario acordados.',
    'No incluyas residuos orgánicos, sanitarios ni peligrosos.',
  ];
}
