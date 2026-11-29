// Run with: flutter test --dart-define-from-file=defines.json
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watchy_core/assets.dart';
import 'package:watchy_core/bundle.dart';
import 'package:watchy_core/icons.dart';
import 'package:watchy_core/ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('builds with the package prefix from defines.json', () {
    expect(assetPackage, 'watchy_core');
    expect(assetPrefix, 'packages/watchy_core/');
  });

  test('every font the app names is in the bundle', () async {
    final families = [for (final f in jsonDecode(await rootBundle.loadString('FontManifest.json')) as List) f['family']];
    for (final name in [titleFont, bodyFont, phosphorFont, '${assetPrefix}Anxler']) {
      expect(families, contains(name));
    }
  });

  test('team, matchup and provider art resolve to bundled assets', () async {
    final assets = (await AssetManifest.loadFromAssetBundle(rootBundle)).listAssets().toSet();
    for (final key in [teamLogo('TOR'), matchupImage('TOR', 'MTL'), providerLogo('ESPN+')]) {
      expect(key, isNotNull);
      expect(assets, contains(key));
    }
  });

  test('icons use the bundled Phosphor family', () {
    expect(Ph.home.fontFamily, phosphorFont);
  });
}
