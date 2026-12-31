// Notifications the phone shows by itself at 10 in the morning, also while the app is closed.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import 'domain.dart';
import 'look.dart';
import 'store.dart';

typedef Reminder = ({DateTime at, String title, String body});

/// The next reminders, soonest first: a few days ahead, on the day, and the day after if it is still unpaid.
List<Reminder> remindersFor(AppData d, DateTime now, {int most = 50}) {
  final list = <Reminder>[
    for (final due in duesUntil(d, addMonths(toDay(now), 3)))
      for (final before in {d.leadDays, 0, -1})
        if (dateOf(addDays(due.date, -before)) case final day)
          (at: DateTime(day.year, day.month, day.day, 10), title: '${dueName(due)} ${whenText(before)}', body: '${amountText(due.amount, due.karat)}، ${dayName(due.date)}'),
  ].where((r) => r.at.isAfter(now)).toList();
  return (list..sort((a, b) => a.at.compareTo(b.at))).take(most).toList();
}

class Reminders {
  Reminders(this._store);
  static final available = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  final Store _store;
  final _plugin = FlutterLocalNotificationsPlugin();
  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
  final allowed = ValueNotifier(false);
  bool _ready = false;
  Timer? _timer;
  AppData? _planned;
  String _plannedOn = '';

  Future<void> start() async {
    if (!available) return;
    await _plugin.initialize(settings: const InitializationSettings(android: AndroidInitializationSettings('ic_notification')));
    _ready = true;
    await check();
    _store.addListener(_changed);
    _changed();
  }

  Future<void> check() async {
    if (_ready) allowed.value = await _android?.areNotificationsEnabled() ?? false;
  }

  /// Android shows its own question, and remembers a refusal.
  Future<void> ask() async {
    if (!_ready || allowed.value) return;
    allowed.value = await _android?.requestNotificationsPermission() ?? false;
  }

  Future<void> openSettings() async => _plugin.openAppNotificationSettings();

  void _changed() {
    if (identical(_planned, _store.data) && _plannedOn == _store.today) return;
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 1), _plan);
  }

  Future<void> _plan() async {
    final data = _planned = _store.data;
    _plannedOn = _store.today;
    try {
      await _plugin.cancelAllPendingNotifications();
      for (final (i, r) in remindersFor(data, DateTime.now()).indexed) {
        if (!identical(_planned, data)) return; // a newer plan has started
        await _plugin.zonedSchedule(
          id: i,
          scheduledDate: tz.TZDateTime.from(r.at, tz.UTC),
          title: r.title,
          body: r.body,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails('dues', 'مواعيد الأقساط والسلف', channelDescription: 'تذكير قبل كل معاد ويوم المعاد', importance: Importance.high, priority: Priority.high, color: brand),
          ),
        );
      }
    } catch (e) {
      debugPrint('$e');
    }
  }
}
