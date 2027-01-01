import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resonia/choir/online/drive_consent.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('vocalart/web_session');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final url = Uri.parse('https://accounts.google.test/consent?state=x');
  late List<Uri> browser;
  Future<bool> open(Uri u) async {
    browser.add(u);
    return true;
  }

  setUp(() => browser = []);
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(channel, null);
  });

  test('iOS: the page over the app says how it ended', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final calls = <MethodCall>[];
    Object? answer = '$driveReturnScheme://drive?durum=ok';
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return answer;
    });
    expect(await openDriveConsent(url, open), DriveOutcome.ok);
    expect(calls.single.method, 'open');
    expect(calls.single.arguments, {
      'url': '$url',
      'scheme': driveReturnScheme,
    });
    answer = '$driveReturnScheme://drive?durum=iptal';
    expect(await openDriveConsent(url, open), DriveOutcome.cancelled);
    // Closed by hand, and a word this app does not know.
    answer = null;
    expect(await openDriveConsent(url, open), isNull);
    answer = '$driveReturnScheme://drive?durum=yeni';
    expect(await openDriveConsent(url, open), isNull);
    expect(browser, isEmpty);
  });

  test('the browser opens where no page can stand over the app', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => throw PlatformException(code: 'web_session'),
    );
    expect(await openDriveConsent(url, open), isNull);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(await openDriveConsent(url, open), isNull);
    expect(browser, [url, url]);
  });

  test('server, site and Android know the same link and words', () {
    final server = File(
      'supabase/functions/_shared/oauth_core.ts',
    ).readAsStringSync();
    expect(server, contains('"$driveReturnScheme://drive"'));
    final site = File('site/drive.html').readAsStringSync();
    for (final o in DriveOutcome.values) {
      expect(server, contains('"${o.code}"'), reason: o.name);
      expect(site, contains('${o.code}: tr'), reason: o.name);
    }
    expect(
      File('android/app/src/main/AndroidManifest.xml').readAsStringSync(),
      contains('android:scheme="$driveReturnScheme" android:host="drive"'),
    );
  });
}
