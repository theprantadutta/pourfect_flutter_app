/// Welcome gifts: something small for coming back in the first week.
///
/// Day one is won or lost on whether a new player comes back at all, and
/// Pourfect's day-1 and day-7 return are its weakest numbers. Three gifts,
/// owner's call (2026-12-22):
///
///   day 2: one hint   ·   day 3: one extra tube   ·   day 7: two hints and a tube
///
/// Each unlocks on its day OR LATER and at most one a day, in order, so a
/// player who skips day 2 is not punished for it: they get the hint on day 4
/// and the tube on day 5. Nothing after day [kWelcomeGiftWindowDays].
///
/// Only for a NEW install. [InstallAge] records an install updating into
/// this build as "long ago", so existing players are not suddenly gifted.
/// Gifts are hint and tube CREDITS, the same ones a star chest grants, so
/// they work offline and are spent exactly as those are.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/analytics/analytics_service.dart';
import 'comeback_reminder.dart';
import 'monetization_controller.dart';
import 'providers.dart';

@immutable
class WelcomeGift {
  /// Day of the install it unlocks on, day 1 being the install day.
  final int day;
  final int hints;
  final int tubes;

  const WelcomeGift({required this.day, this.hints = 0, this.tubes = 0});
}

const List<WelcomeGift> kWelcomeGifts = [
  WelcomeGift(day: 2, hints: 1),
  WelcomeGift(day: 3, tubes: 1),
  WelcomeGift(day: 7, hints: 2, tubes: 1),
];

/// After this day of the install nothing more is handed out.
const int kWelcomeGiftWindowDays = 14;

DateTime _dateOf(DateTime t) => DateTime(t.year, t.month, t.day);

/// Day of the install [now] falls on, by local calendar date: 1 on the day
/// it was installed, 2 the next, whatever the hour.
int installDay(DateTime firstSeen, DateTime now) =>
    // Rounded: across a daylight-saving change two local midnights are 23
    // or 25 hours apart, and truncating 23 would make it the same day.
    (_dateOf(now).difference(_dateOf(firstSeen)).inHours / 24).round() + 1;

/// The gift waiting now, or null. Pure, so the rules are tested directly.
///
/// [claimed] gifts already collected, in order; [lastClaimed] the local date
/// the last one was collected, which keeps it to one a day.
WelcomeGift? pendingWelcomeGift({
  required DateTime? firstSeen,
  required DateTime now,
  required int claimed,
  required DateTime? lastClaimed,
}) {
  // Unknown, or recorded as "long ago" (epoch 0): not a new install.
  if (firstSeen == null || firstSeen.millisecondsSinceEpoch == 0) return null;
  if (claimed >= kWelcomeGifts.length) return null;
  final day = installDay(firstSeen, now);
  if (day > kWelcomeGiftWindowDays) return null;
  if (lastClaimed != null && _dateOf(lastClaimed) == _dateOf(now)) return null;
  final gift = kWelcomeGifts[claimed];
  return day >= gift.day ? gift : null;
}

class WelcomeGifts {
  final Ref _ref;

  WelcomeGifts(this._ref);

  static const _claimedKey = 'pourfect.welcome_gifts.claimed';
  static const _lastKey = 'pourfect.welcome_gifts.last_claimed_at';

  /// The clock. Tests replace it.
  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  bool _collecting = false;

  Future<WelcomeGift?> pending() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final last = prefs.getInt(_lastKey);
      return pendingWelcomeGift(
        firstSeen: await InstallAge.firstSeen(),
        now: clock(),
        claimed: prefs.getInt(_claimedKey) ?? 0,
        lastClaimed: last == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(last),
      );
    } catch (e) {
      debugPrint('[gift] could not read: $e');
      return null;
    }
  }

  /// Hands [gift] over. Recorded BEFORE the credits land, so a crash midway
  /// can lose a gift but never pay one out twice.
  Future<bool> collect(WelcomeGift gift) async {
    if (_collecting) return false;
    _collecting = true;
    try {
      if (await pending() != gift) return false;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_claimedKey, kWelcomeGifts.indexOf(gift) + 1);
      await prefs.setInt(_lastKey, clock().millisecondsSinceEpoch);

      final money = _ref.read(monetizationProvider.notifier);
      for (var i = 0; i < gift.hints; i++) {
        await money.grantHintCredit();
      }
      for (var i = 0; i < gift.tubes; i++) {
        await money.grantExtraTubeCredit();
      }
      _ref
          .read(analyticsServiceProvider)
          .log(
            WelcomeGiftCollected(
              day: gift.day,
              hints: gift.hints,
              tubes: gift.tubes,
            ),
          );
      return true;
    } catch (_) {
      return false;
    } finally {
      _collecting = false;
    }
  }

  /// Whether more gifts follow [gift], for the dialog's "come back" line.
  bool hasMoreAfter(WelcomeGift gift) => gift != kWelcomeGifts.last;
}

final welcomeGiftsProvider = Provider<WelcomeGifts>(WelcomeGifts.new);
