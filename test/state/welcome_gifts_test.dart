import 'package:flutter_test/flutter_test.dart';
import 'package:pourfect_flutter_app/state/welcome_gifts.dart';

void main() {
  final installed = DateTime(2027, 1, 5, 21, 30);
  DateTime day(int n, {int hour = 9}) =>
      DateTime(2027, 1, 5 + n - 1, hour);

  WelcomeGift? pending(DateTime now, {int claimed = 0, DateTime? last}) =>
      pendingWelcomeGift(
        firstSeen: installed,
        now: now,
        claimed: claimed,
        lastClaimed: last,
      );

  test('nothing on the install day, a hint on day 2 at any hour', () {
    expect(pending(day(1, hour: 23)), isNull);
    expect(pending(day(2, hour: 0)), same(kWelcomeGifts[0]));
    expect(kWelcomeGifts[0].hints, 1);
  });

  test('the tube waits for day 3, the week gift for day 7', () {
    expect(pending(day(2, hour: 20), claimed: 1, last: day(2)), isNull);
    expect(pending(day(3), claimed: 1, last: day(2)), same(kWelcomeGifts[1]));
    expect(pending(day(6), claimed: 2, last: day(3)), isNull);
    expect(pending(day(7), claimed: 2, last: day(3)), same(kWelcomeGifts[2]));
    expect(pending(day(8), claimed: 3, last: day(7)), isNull);
  });

  test('a skipped day is not lost: one gift a day, in order', () {
    expect(pending(day(5)), same(kWelcomeGifts[0]));
    expect(pending(day(5, hour: 18), claimed: 1, last: day(5)), isNull);
    expect(pending(day(6), claimed: 1, last: day(5)), same(kWelcomeGifts[1]));
  });

  test('nothing after the window', () {
    expect(pending(day(kWelcomeGiftWindowDays + 1)), isNull);
  });

  test('an install that updated into this build gets nothing', () {
    expect(
      pendingWelcomeGift(
        firstSeen: DateTime.fromMillisecondsSinceEpoch(0),
        now: day(2),
        claimed: 0,
        lastClaimed: null,
      ),
      isNull,
    );
    expect(
      pendingWelcomeGift(
        firstSeen: null,
        now: day(2),
        claimed: 0,
        lastClaimed: null,
      ),
      isNull,
    );
  });

  test('day counting survives a daylight-saving night', () {
    // 23 hours between two local midnights still counts as a new day.
    expect(installDay(DateTime(2027, 3, 27, 22), DateTime(2027, 3, 28, 1)), 2);
  });
}
