import 'dart:ui';

import 'package:share_plus/share_plus.dart';

import '../models/ecopoint.dart';

class EcopointShareService {
  String textFor(Ecopoint point) {
    final map = Uri.https('www.openstreetmap.org', '/', {
      'mlat': '${point.latitude}',
      'mlon': '${point.longitude}',
    }).replace(fragment: 'map=17/${point.latitude}/${point.longitude}');
    return 'EcoQuest · ${point.name}\n${point.address}\n'
        'Estado: ${point.isActive ? 'Activo' : 'Inactivo'}\n'
        'Horario general: ${point.openingHours}\n'
        'Materiales: ${point.acceptedMaterials.map((m) => m.label).join(', ')}\n'
        '$map\n'
        '${point.isDemonstrative ? 'Ecopunto y horarios simulados, no verificados para uso real.' : 'Información registrada en el prototipo. Sin verificación oficial.'}';
  }

  Future<void> share(Ecopoint point, {Rect? origin}) async {
    await SharePlus.instance.share(
      ShareParams(
        text: textFor(point),
        subject: 'EcoQuest · ${point.name}',
        sharePositionOrigin: origin,
      ),
    );
  }
}
