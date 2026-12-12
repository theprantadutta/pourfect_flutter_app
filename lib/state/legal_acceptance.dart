/// Legal document version, and the launch counter.
///
/// There is no acceptance screen any more (removed 2026-12-12, owner's call:
/// it blocked a returning player before they could play). The Terms bind by
/// use, and the documents are in Settings and on the store listing.
///
/// ONE shared version covers all three documents — `assets/legal/privacy.md`,
/// `terms.md` and `refund.md`. Whenever any of them materially changes, bump
/// [currentLegalVersion] AND the `**Legal Version:**` header in all three
/// files, and keep the four in lockstep. Acceptance counts as current only when
/// the stored version matches exactly, so a bump asks everybody to review
/// again.
library;

import 'package:shared_preferences/shared_preferences.dart';

class LegalAcceptance {
  LegalAcceptance._();

  /// Bump on every material change to ANY of the three legal documents.
  static const String currentLegalVersion = '1.1';

  static const String _versionKey = 'pourfect.legal.accepted_version';
  static const String _launchCountKey = 'pourfect.launch_count';

  /// True only when the CURRENT version has been accepted.
  static Future<bool> isCurrentVersionAccepted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_versionKey) == currentLegalVersion;
    } catch (_) {
      // If prefs cannot be read, fail safe by treating it as not accepted.
      // Showing the documents an extra time is recoverable; silently treating
      // an unknown state as consent is not.
      return false;
    }
  }

  static Future<void> recordAccepted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_versionKey, currentLegalVersion);
    } catch (_) {
      // Non-critical — acceptance is simply requested again next launch.
    }
  }

  /// Increments and returns how many times the app has been launched.
  static Future<int> recordLaunch() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final count = (prefs.getInt(_launchCountKey) ?? 0) + 1;
      await prefs.setInt(_launchCountKey, count);
      return count;
    } catch (_) {
      // Unknown launch count is treated as a first launch, which errs toward
      // letting somebody play rather than gating them on a prefs failure.
      return 1;
    }
  }
}
