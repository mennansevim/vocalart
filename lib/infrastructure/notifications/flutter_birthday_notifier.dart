import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../choir/data/birthday_reminders.dart';
import '../../choir/domain/birthday_plan.dart';
import '../../domain/lang.dart';
import 'flutter_practice_reminder_platform.dart';

/// Birthday reminders on the phone. Set-up and permission are the practice
/// reminder's; the ids and the Android channel are its own, so neither plan
/// cancels the other.
class FlutterBirthdayNotifier implements BirthdayNotifier {
  FlutterBirthdayNotifier({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  /// Practice reminders hold 1701–1716.
  static const firstId = 1801;
  static const channelId = 'choir_birthdays_v1';

  final FlutterLocalNotificationsPlugin _plugin;
  late final _driver = FlutterLocalNotificationDriver(plugin: _plugin);
  Future<bool>? _ready;

  Future<bool> _prepare() =>
      _ready ??= _driver.initialize().catchError((Object error) {
        debugPrint('Birthday reminders unavailable: $error');
        return false;
      });

  @override
  Future<bool> askPermission() async {
    if (!await _prepare()) return false;
    try {
      if (await _driver.notificationsEnabled() ?? false) return true;
      return await _driver.requestNotificationsPermission() ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> plan(List<BirthdayNote> notes) async {
    if (!await _prepare()) return;
    for (var i = 0; i < maxBirthdayNotes; i++) {
      await _plugin.cancel(id: firstId + i);
    }
    if (notes.isEmpty) return;
    tz_data.initializeTimeZones();
    final zone = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(zone.identifier));
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        tr('Korist doğum günleri', 'Singers\' birthdays'),
        channelDescription: tr(
          'Şefin girdiği doğum günleri',
          'Birthdays the conductor entered',
        ),
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentSound: true,
      ),
    );
    final now = tz.TZDateTime.now(tz.local);
    for (final (i, n) in notes.take(maxBirthdayNotes).indexed) {
      final at = tz.TZDateTime(
        tz.local,
        n.at.year,
        n.at.month,
        n.at.day,
        n.at.hour,
      );
      if (!at.isAfter(now)) continue;
      await _plugin.zonedSchedule(
        id: firstId + i,
        title: n.title,
        body: n.body,
        scheduledDate: at,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: 'choir-birthday',
      );
    }
  }
}
