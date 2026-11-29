import 'package:watchy_core/bundle.dart';
import 'package:watchy_core/main.dart' as watchy;

/// The phone app is the shared Watchy app from watchy core/ (package `watchy_core`) with the
/// Android and iOS runners of this repo around it.
Future<void> main() {
  if (assetPackage != 'watchy_core') {
    // Without the define the app looks for its fonts and art under the wrong keys.
    throw StateError('Build Watchy with --dart-define-from-file=defines.json');
  }
  return watchy.main();
}
