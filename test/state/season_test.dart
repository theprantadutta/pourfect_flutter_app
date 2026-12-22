import 'package:flutter_test/flutter_test.dart';
import 'package:pourfect_flutter_app/state/season.dart';

void main() {
  test('winter 2026 runs from Dec 15 to the end of January, UTC', () {
    expect(activeSeason(DateTime.utc(2026, 12, 14, 23, 59)), isNull);
    expect(activeSeason(DateTime.utc(2026, 12, 15))?.key, 'winter_2026');
    expect(activeSeason(DateTime.utc(2027, 1, 31, 23, 59))?.key, 'winter_2026');
    expect(activeSeason(DateTime.utc(2027, 2, 1)), isNull);
  });

  test('the season unlocks exactly the ids the API catalogue lists', () {
    expect(kSeasons.single.items, ['snowball', 'snowcap']);
  });
}
