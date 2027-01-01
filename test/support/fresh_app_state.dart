import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/choir/online/online_choir_controller.dart';
import 'package:resonia/domain/lang.dart';
import 'package:resonia/l10n/catalogs.dart';
import 'package:resonia/trainer/domain/music.dart';
import 'package:resonia/trainer/koro/range_result_share.dart';
import 'package:resonia/trainer/learn/package_flow.dart';
import 'package:resonia/trainer/stats/badge_shelf.dart';
import 'package:resonia/trainer/ui/kit.dart';

/// Puts back what the app keeps for as long as its process lives, so that a
/// test file in a bundle (tool/test_bundles.dart) starts as it would alone.
/// New app-wide state that a test can change belongs here too.
void freshAppState() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  // A screen size set without a tear-down moves every later layout.
  for (final view in binding.platformDispatcher.views) {
    view.reset();
  }
  rootBundle.clear();
  imageCache
    ..clear()
    ..clearLiveImages();
  Lang.catalogs = translationCatalogs;
  Lang.use('tr');
  NoteNames.current = NoteNotation.solfege;
  TC.use(TrainerBrightness.light);
  OnlineConfig.startFailed = false;
  debugCardSharer = null;
  debugRangeCardSharer = null;
  packageTonesOverride = null;
}
