import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

/// Fotografías aportadas por el administrador, sin descarga de imágenes externas.
class EcopointPhotoService {
  EcopointPhotoService({Future<Directory> Function()? documentsDirectory})
    : _documentsDirectory =
          documentsDirectory ?? getApplicationDocumentsDirectory;

  final Future<Directory> Function() _documentsDirectory;
  Future<String?> choose() async {
    final picker = ImagePicker();
    final pending = await picker.retrieveLostData();
    final recovered = pending.files?.firstOrNull;
    if (recovered != null) return recovered.path;
    return _pick(ImageSource.gallery);
  }

  Future<String?> capture() => _pick(ImageSource.camera);

  Future<String?> _pick(ImageSource source) async {
    final image = await ImagePicker().pickImage(
      source: source,
      maxWidth: 2000,
      maxHeight: 2000,
      imageQuality: 90,
      requestFullMetadata: false,
    );
    return image?.path;
  }

  Future<String> persist(String sourcePath) async {
    final documents = await _documentsDirectory();
    final directory = Directory('${documents.path}/ecopoint_photos');
    await directory.create(recursive: true);
    final extension = sourcePath.split('.').last.toLowerCase();
    final safeExtension = RegExp(r'^[a-z0-9]{1,5}$').hasMatch(extension)
        ? extension
        : 'jpg';
    final target =
        '${directory.path}/${DateTime.now().microsecondsSinceEpoch}.$safeExtension';
    return (await File(sourcePath).copy(target)).path;
  }
}
