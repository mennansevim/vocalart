import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// How Google's consent page for the choir's Drive ended, as the server says
/// it in the app link (`DriveOutcome` in supabase/functions/_shared/
/// oauth_core.ts). Whether Drive is connected is read from the server all
/// the same: the link only chooses the words.
enum DriveOutcome {
  ok('ok'),
  expired('sure'),
  notAllowed('yetki'),
  noLastingAccess('izin'),
  cancelled('iptal'),
  failed('hata');

  const DriveOutcome(this.code);
  final String code;

  static DriveOutcome? of(String? link) {
    final code = Uri.tryParse(link ?? '')?.queryParameters['durum'];
    return values.where((o) => o.code == code).firstOrNull;
  }
}

const driveReturnScheme = 'com.mennansevim.vocalart';
const _web = MethodChannel('vocalart/web_session');

/// Shows [url] over the app, in a page that closes by itself when the
/// consent is over. Where there is no such page (Android) the browser opens
/// with [openUrl] and its last step brings the app back to the front.
///
/// Null when the page does not say how it ended: closed by hand, or the
/// browser was opened and is not finished yet.
Future<DriveOutcome?> openDriveConsent(
  Uri url,
  Future<bool> Function(Uri url) openUrl,
) async {
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
    try {
      final link = await _web.invokeMethod<String>('open', {
        'url': '$url',
        'scheme': driveReturnScheme,
      });
      return DriveOutcome.of(link);
    } on PlatformException {
      // No page could be shown over the app: the browser still can.
    } on MissingPluginException {
      // Likewise.
    }
  }
  await openUrl(url);
  return null;
}
