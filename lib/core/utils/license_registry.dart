import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

/// Registers bundled license notices (Manrope font OFL) so the license page
/// shows the local license text without network access.
void registerBundledLicenses() {
  LicenseRegistry.addLicense(() async* {
    final String license = await rootBundle.loadString(
      'assets/licenses/Manrope-OFL.txt',
    );
    yield LicenseEntryWithLineBreaks(<String>['Manrope'], license);
  });
}
