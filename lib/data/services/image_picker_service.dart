import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;

import '../repositories/picker_port.dart';

/// Native Android Photo Picker integration. Returns locally available images
/// without requesting broad gallery permissions. Original quality is kept
/// (no compression or resizing parameters).
class ImagePickerService implements ImagePickerPort {
  ImagePickerService({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<List<PickedImage>> pickImages() async {
    final List<XFile> files = await _picker.pickMultiImage();
    return files.map(_toPicked).toList(growable: false);
  }

  @override
  Future<List<PickedImage>> retrieveLostImages() async {
    final LostDataResponse response = await _picker.retrieveLostData();
    if (response.isEmpty) return const <PickedImage>[];
    final List<XFile>? files = response.files;
    if (files != null && files.isNotEmpty) {
      return files.map(_toPicked).toList(growable: false);
    }
    final XFile? single = response.file;
    if (single != null) {
      return <PickedImage>[_toPicked(single)];
    }
    return const <PickedImage>[];
  }

  PickedImage _toPicked(XFile file) {
    final String name = file.name.trim().isNotEmpty
        ? file.name.trim()
        : p.basename(file.path);
    return PickedImage(sourcePath: file.path, name: name);
  }
}
