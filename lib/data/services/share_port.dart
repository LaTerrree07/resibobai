import 'package:share_plus/share_plus.dart';

/// Explicit sharing through the platform share sheet. Only called from a user
/// action.
abstract interface class SharePort {
  Future<void> shareFile({required String absolutePath});

  Future<void> shareFiles({required List<String> absolutePaths});
}

class SharePlusPort implements SharePort {
  @override
  Future<void> shareFile({required String absolutePath}) async {
    await SharePlus.instance.share(
      ShareParams(files: <XFile>[XFile(absolutePath)]),
    );
  }

  @override
  Future<void> shareFiles({required List<String> absolutePaths}) async {
    await SharePlus.instance.share(
      ShareParams(
        files: absolutePaths.map((String p) => XFile(p)).toList(),
      ),
    );
  }
}
