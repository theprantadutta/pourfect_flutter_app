// The first-day "remind me tomorrow" notification: when it is armed, and when
// it is deliberately not. See lib/state/comeback_reminder.dart.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pourfect_flutter_app/services/analytics/analytics_service.dart';
import 'package:pourfect_flutter_app/services/api/api_client.dart';
import 'package:pourfect_flutter_app/services/api/push_service.dart';
import 'package:pourfect_flutter_app/state/comeback_reminder.dart';
import 'package:pourfect_flutter_app/state/notification_prefs.dart';
import 'package:pourfect_flutter_app/state/providers.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeScheduler implements ReminderScheduler {
  final calls = <({DateTime at, String title, String body})>[];
  bool succeed = true;

  @override
  Future<bool> schedule({
    required DateTime at,
    required String title,
    required String body,
  }) async {
    calls.add((at: at, title: title, body: body));
    return succeed;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final installed = DateTime(2026, 12, 12, 9);

  late FakeScheduler scheduler;
  late RecordingAnalyticsService analytics;

  ProviderContainer harness({
    PushPermission permission = PushPermission.granted,
  }) {
    final client = ApiClient(
      httpClient: MockClient((_) async => http.Response('', 503)),
      baseUrl: 'https://api.test',
      tokenProvider: ({bool forceRefresh = false}) async => 'tok',
    );
    final container = ProviderContainer(
      overrides: [
        pushServiceProvider.overrideWithValue(
          PushService(
            client: () => client,
            readPermission: () async => permission,
            requestPermission: () async => PushPermission.granted,
            readToken: () async => null,
          ),
        ),
        reminderSchedulerProvider.overrideWithValue(scheduler),
        analyticsServiceProvider.overrideWithValue(analytics),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    scheduler = FakeScheduler();
    analytics = RecordingAnalyticsService();
  });

  Future<ComebackResult> arm(
    ProviderContainer c, {
    int level = 1,
    Duration after = const Duration(hours: 1),
  }) => c
      .read(comebackReminderProvider)
      .armAfterWin(levelId: level, now: installed.add(after));

  group('install age', () {
    test('a first launch is "now"; an update into it counts as old', () async {
      await InstallAge.record(1, now: installed);
      expect(await InstallAge.firstSeen(), installed);

      SharedPreferences.setMockInitialValues({});
      await InstallAge.record(7, now: installed);
      expect(
        (await InstallAge.firstSeen())!.millisecondsSinceEpoch,
        0,
        reason: 'an existing player must not look new for a day',
      );
    });

    test('kept from the first launch, never moved later', () async {
      await InstallAge.record(1, now: installed);
      await InstallAge.record(2, now: installed.add(const Duration(days: 3)));
      expect(await InstallAge.firstSeen(), installed);
    });
  });

  group('arming after a win', () {
    setUp(() => InstallAge.record(1, now: installed));

    test('schedules for 20 hours later, about the next level', () async {
      final result = await arm(harness(), level: 1);

      expect(result, ComebackResult.scheduled);
      expect(scheduler.calls, hasLength(1));
      final call = scheduler.calls.single;
      expect(
        call.at,
        installed.add(const Duration(hours: 1)).add(kComebackDelay),
      );
      expect(call.title, contains('2'), reason: 'the NEXT level, not this one');
    });

    test('not without permission: Android would drop it silently', () async {
      for (final p in [PushPermission.notAsked, PushPermission.denied]) {
        scheduler.calls.clear();
        expect(await arm(harness(permission: p)), ComebackResult.noPermission);
        expect(scheduler.calls, isEmpty);
      }
    });

    test('not past the first day: the server reminders take over', () async {
      final result = await arm(
        harness(),
        after: kComebackWindow + const Duration(minutes: 1),
      );
      expect(result, ComebackResult.tooOld);
      expect(scheduler.calls, isEmpty);
    });

    test('not when the player switched reminders off', () async {
      final c = harness();
      c.read(notificationPrefsProvider.notifier).state = c
          .read(notificationPrefsProvider)
          .copyWith(
            prefs: const NotificationPreferences(reminders: false, news: true),
          );
      expect(await arm(c), ComebackResult.prefOff);
      expect(scheduler.calls, isEmpty);
    });

    test('a platform refusal is reported, not thrown', () async {
      scheduler.succeed = false;
      expect(await arm(harness()), ComebackResult.failed);
    });

    test('every outcome is logged with its reason', () async {
      await arm(harness());
      await arm(harness(permission: PushPermission.denied));
      final logged = analytics.events
          .whereType<ComebackReminderArmed>()
          .map((e) => e.result)
          .toList();
      expect(logged, ['scheduled', 'no_permission']);
    });
  });

  test('no install time at all is treated as old', () async {
    expect(await arm(harness()), ComebackResult.tooOld);
  });
}
