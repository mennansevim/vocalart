// AUDIO-PIANO-02: CC BY 3.0 asks for the credit where the learner can read it.
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/trainer/audio/piano_licence.dart';

import 'trainer_app_test.dart' show app, memoryStore, settle, tapKey;

void main() {
  testWidgets('Settings names who recorded the piano', (tester) async {
    final store = memoryStore({'onboardingDone': true, 'setupDone': true});
    await store.load();
    await tester.pumpWidget(app(store));
    await settle(tester);
    await tapKey(tester, 'open_settings');
    await tapKey(tester, 'settings_about');
    await tester.tap(find.text('Teşekkürler'));
    await settle(tester);
    expect(find.textContaining(pianoCreditTr), findsOneWidget);
    expect(find.textContaining('Üçüncü taraf'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('the licence list carries the credit', () async {
    registerPianoLicence();
    final entry = await LicenseRegistry.licenses.firstWhere(
      (e) => e.packages.contains('Salamander Grand Piano'),
    );
    expect(
      entry.paragraphs.map((p) => p.text).join(' '),
      contains('CC BY 3.0'),
    );
  });
}
