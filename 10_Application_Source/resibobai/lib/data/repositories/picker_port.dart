/// A locally selected image from the system picker.
class PickedImage {
  const PickedImage({required this.sourcePath, required this.name});

  final String sourcePath;
  final String name;
}

/// Picker abstraction so import tests can run without platform channels.
abstract interface class ImagePickerPort {
  Future<List<PickedImage>> pickImages();
  Future<List<PickedImage>> retrieveLostImages();
}
