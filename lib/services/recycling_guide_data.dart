import '../models/recycling_guide.dart';

/// Contenido educativo disponible sin conexión, reemplazable por datos locales.
abstract final class RecyclingGuideData {
  static const document = GuideDocument(
    educationTitle: 'Pequeñas acciones, grandes cambios',
    educationDescription: 'Aprende a separar tus residuos y dales una nueva vida. Juntos construimos un Cusco más limpio y sostenible.',
    categories: categories,
  );
  static const categories = [
    RecyclingGuide(
      material: GuideMaterial.plastic,
      name: 'Plástico',
      summary: 'Botellas y envases plásticos',
      description: 'Los plásticos pueden transformarse en nuevos productos. Separa los envases limpios y secos según su tipo para facilitar su reciclaje.',
      accepted: [
        GuideWaste(
          name: 'Botellas de bebidas',
          description: 'Botellas de agua, gaseosas y otras bebidas, vacías y sin restos de líquido.',
          classification: 'PET 1',
        ),
        GuideWaste(
          name: 'Envases de limpieza',
          description: 'Envases de detergente, champú y productos de higiene doméstica, vacíos y enjuagados.',
          classification: 'PEAD 2',
        ),
      ],
      warnings: [
        'No incluyas envases de pesticidas, medicamentos ni residuos sanitarios.',
        'Las bolsas, envolturas y tecnopor requieren recepción específica.',
      ],
    ),
    RecyclingGuide(
      material: GuideMaterial.paper,
      name: 'Papel',
      summary: 'Hojas, periódicos y cuadernos',
      description: 'El papel limpio y seco puede convertirse en nuevas fibras. Sepáralo de la humedad y de los restos de comida para recuperarlo.',
      accepted: [
        GuideWaste(
          name: 'Hojas y cuadernos',
          description: 'Hojas de oficina y cuadernos sin espirales ni cubiertas plásticas.',
        ),
        GuideWaste(
          name: 'Periódicos y sobres',
          description: 'Papel de periódico y sobres sin ventanas plásticas.',
        ),
      ],
      warnings: [
        'No incluyas papel higiénico, servilletas usadas ni papel con grasa.',
        'Separa recibos térmicos y papel plastificado.',
      ],
    ),
    RecyclingGuide(
      material: GuideMaterial.cardboard,
      name: 'Cartón',
      summary: 'Cajas y embalajes limpios',
      description: 'Las cajas de cartón pueden volver a ser materia prima cuando están secas y sin restos de alimentos. Desármalas para aprovechar mejor el espacio.',
      accepted: [
        GuideWaste(
          name: 'Cajas de embalaje',
          description:
              'Cartón corrugado limpio, aplanado y sin cintas plásticas.',
        ),
        GuideWaste(
          name: 'Cajas y tubos de cartón',
          description:
              'Cajas de cereales y tubos sin recubrimientos ni residuos.',
        ),
      ],
      warnings: [
        'Separa las partes manchadas con grasa o comida.',
        'Los envases multicapa de bebidas requieren recepción específica.',
      ],
    ),
    RecyclingGuide(
      material: GuideMaterial.glass,
      name: 'Vidrio',
      summary: 'Botellas y frascos de vidrio',
      description: 'Las botellas y frascos de vidrio pueden recuperarse como materia prima. Entrégalos vacíos, sin tapas y separados de otros objetos.',
      accepted: [
        GuideWaste(
          name: 'Botellas de vidrio',
          description: 'Botellas de bebidas vacías, enjuagadas y sin corchos.',
        ),
        GuideWaste(
          name: 'Frascos de conservas',
          description: 'Frascos de mermeladas y alimentos, sin restos de comida ni tapas.',
        ),
      ],
      warnings: [
        'No mezcles cerámica, espejos, ventanas ni vidrio resistente al calor.',
        'Los focos y fluorescentes necesitan una gestión especial.',
        'Consulta antes de llevar vidrio roto y evita manipular bordes cortantes.',
      ],
    ),
    RecyclingGuide(
      material: GuideMaterial.metal,
      name: 'Metal',
      summary: 'Latas de aluminio y acero',
      description: 'El aluminio y el acero de los envases pueden recuperarse. Separa las latas limpias y secas para facilitar su aprovechamiento.',
      accepted: [
        GuideWaste(
          name: 'Latas de aluminio',
          description: 'Latas de bebidas vacías y enjuagadas.',
          classification: 'Aluminio',
        ),
        GuideWaste(
          name: 'Latas de conservas',
          description: 'Envases de acero sin restos de alimentos. Evita tocar bordes afilados.',
          classification: 'Acero',
        ),
      ],
      warnings: [
        'No incluyas pilas, baterías ni envases con sustancias peligrosas.',
        'Los aerosoles y recipientes presurizados requieren recepción específica; no los perfores.',
      ],
    ),
  ];
}
