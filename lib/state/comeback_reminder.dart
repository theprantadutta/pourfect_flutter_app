/// "Remind me tomorrow": one local notification for a new player's first day.
///
/// Why it exists. In November 2026 week-one return was 7-11%, and server
/// pushes reached three players: the offer came after the third level
/// cleared, and most new players had left before then. Snake Classic, run by
/// the same owner, found the same thing and measured it: server pushes were
/// opened 0.24% of the time, and the one notification worth keeping was a
/// LOCAL reminder for the day after install, offered at a win.
///
/// The rules, each one a lesson from there:
/// - **One, and it moves.** Re-armed after every campaign win with a fixed
///   id, so it lands [kComebackDelay] after the player's LATEST session and
///   replaces itself instead of stacking.
/// - **First day only.** Armed only within [kComebackWindow] of install, so
///   it fires by about 48 hours in. After that the server's daily reminders
///   take over, and the server skips accounts younger than 48 hours, so the
///   two never land on the same day.
/// - **Never without permission.** Android 13+ drops a post silently when
///   the app may not notify, so it is not scheduled at all then, and the
///   reason is logged.
/// - **The player's switch wins.** "Daily Pour reminders" off means none.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/l10n.dart';
import '../services/analytics/analytics_service.dart';
import '../services/api/push_service.dart';
import '../services/notifications/notification_service.dart';
import 'notification_prefs.dart';
import 'providers.dart';

/// How long after the latest win the reminder lands: about this time
/// tomorrow, a little early so it comes before the same habit slot.
const Duration kComebackDelay = Duration(hours: 20);

/// Armed only this soon after install, so the last one fires by roughly
/// 48 hours: the age at which the server's own reminders start.
const Duration kComebackWindow = Duration(hours: 28);

/// The notification's id. Fixed, so arming again replaces it.
const int kComebackNotificationId = 41000;

/// Why the reminder was or was not armed. The analytics value is [key].
enum ComebackResult {
  scheduled('scheduled'),
  noPermission('no_permission'),
  prefOff('pref_off'),
  tooOld('too_old'),
  failed('failed');

  const ComebackResult(this.key);
  final String key;
}

/// When this install was first opened, as far as this app knows.
///
/// Recorded on every launch, kept from the first. An install that updates to
/// the build that introduced this has launched before (the launch counter is
/// older), so it is recorded as "long ago" rather than "now": otherwise every
/// existing player would look new for a day and get a reminder on top of the
/// server's.
class InstallAge {
  InstallAge._();

  static const _key = 'pourfect.install.first_seen_at';

  /// Call once per launch with the launch count, after it was incremented.
  static Future<void> record(int launchCount, {DateTime? now}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.containsKey(_key)) return;
      final at = launchCount <= 1
          ? (now ?? DateTime.now()).millisecondsSinceEpoch
          : 0;
      await prefs.setInt(_key, at);
    } catch (_) {}
  }

  /// When this install was first opened, or null if unknown.
  static Future<DateTime?> firstSeen() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final at = prefs.getInt(_key);
      return at == null ? null : DateTime.fromMillisecondsSinceEpoch(at);
    } catch (_) {
      return null;
    }
  }
}

/// Posts the notification. A seam so the rules are testable without the
/// platform plugin.
abstract interface class ReminderScheduler {
  Future<bool> schedule({
    required DateTime at,
    required String title,
    required String body,
  });
}

class _PluginScheduler implements ReminderScheduler {
  const _PluginScheduler();

  @override
  Future<bool> schedule({
    required DateTime at,
    required String title,
    required String body,
  }) => NotificationService.shared.scheduleOnce(
    id: kComebackNotificationId,
    at: at,
    title: title,
    body: body,
    // A tap opens the hub, where the next level is the big card. `kind`
    // tells the open apart from the server's in analytics.
    data: const {'kind': 'comeback', 'nav_route': 'home'},
  );
}

final reminderSchedulerProvider = Provider<ReminderScheduler>(
  (ref) => const _PluginScheduler(),
);

class ComebackReminder {
  ComebackReminder(this._ref);

  final Ref _ref;

  /// Arms (or moves) the reminder after a campaign win on [levelId]. Never
  /// throws: it runs fire-and-forget behind the win screen.
  Future<ComebackResult> armAfterWin({
    required int levelId,
    DateTime? now,
  }) async {
    final at = now ?? DateTime.now();
    final result = await _arm(levelId: levelId, now: at);
    _ref
        .read(analyticsServiceProvider)
        .log(ComebackReminderArmed(result: result.key, levelId: levelId));
    debugPrint('[reminder] level $levelId: ${result.key}');
    return result;
  }

  Future<ComebackResult> _arm({
    required int levelId,
    required DateTime now,
  }) async {
    try {
      final first = await InstallAge.firstSeen();
      if (first == null || now.difference(first) > kComebackWindow) {
        return ComebackResult.tooOld;
      }
      if (!_ref.read(notificationPrefsProvider).prefs.reminders) {
        return ComebackResult.prefOff;
      }
      final permission = await _ref
          .read(pushServiceProvider)
          .refreshPermission();
      if (permission != PushPermission.granted) {
        return ComebackResult.noPermission;
      }
      final l10n = appL10n();
      final ok = await _ref
          .read(reminderSchedulerProvider)
          .schedule(
            at: now.add(kComebackDelay),
            title: l10n.notifComebackTitle(levelId + 1),
            body: l10n.notifComebackBody,
          );
      return ok ? ComebackResult.scheduled : ComebackResult.failed;
    } catch (_) {
      return ComebackResult.failed;
    }
  }
}

final comebackReminderProvider = Provider<ComebackReminder>(
  ComebackReminder.new,
);
