/// Seasons: limited windows that dress the game up and unlock a souvenir.
///
/// The SERVER decides ownership (`Seasons` in the API's CosmeticCatalogue):
/// clearing a level or a Daily Pour inside the window unlocks that season's
/// items for good. This side only mirrors the dates, to decorate the daily
/// card and screen while a season runs and to word the collection's hint.
/// Keep both lists identical.
library;

import 'package:flutter/foundation.dart';

@immutable
class Season {
  final String key;
  final DateTime startsUtc;
  final DateTime endsUtc;

  /// The cosmetic ids this season unlocks.
  final List<String> items;

  const Season(this.key, this.startsUtc, this.endsUtc, this.items);

  bool contains(DateTime t) {
    final u = t.toUtc();
    return !u.isBefore(startsUtc) && u.isBefore(endsUtc);
  }
}

final List<Season> kSeasons = [
  Season(
    'winter_2026',
    DateTime.utc(2026, 12, 15),
    DateTime.utc(2027, 2, 1),
    const ['snowball', 'snowcap'],
  ),
];

/// The clock seasons are judged by. Tests replace it.
@visibleForTesting
DateTime Function() seasonClock = DateTime.now;

/// The season running now, or null.
Season? activeSeason([DateTime? now]) {
  final t = now ?? seasonClock();
  for (final s in kSeasons) {
    if (s.contains(t)) return s;
  }
  return null;
}
