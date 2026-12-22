/// The way in to today's challenge, with the player's rank stuck on it.
///
/// The only blue on the hub, because blue is the daily's color everywhere
/// else — the challenge screen stands on a blue ground, so the card is a
/// preview of where it goes. It sits UNDER the hero card and is shorter than
/// it: a daily competing with PLAY would put a first-time player back to
/// choosing between two things they do not yet understand.
///
/// The clock is on the card rather than behind it. A challenge that is merely
/// "open" says nothing about whether to play it now; the countdown is the
/// whole reason a daily works.
///
/// **The caller hides it entirely when there is no backend.** A build with no
/// server configured gets the game it already had rather than a card that
/// never works. Every other state — loading, played, unreachable — still
/// draws the card, so the hub does not change shape under the player.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../../state/season.dart';
import '../theme/toy.dart';
import 'snow.dart';
import 'streak_glyphs.dart';
import 'toy_kit.dart';

class DailyCard extends StatelessWidget {
  /// Null while today's board is still being fetched.
  final bool? played;

  /// Stars already earned today, if it has been played.
  final int? stars;

  /// True when a backend exists but today's board could not be had.
  final bool unavailable;

  /// The player's campaign position, or null for every reason there is none:
  /// offline, no stars yet, or hidden from the boards by choice.
  final int? rank;

  final VoidCallback onOpenDaily;
  final VoidCallback onOpenLeaderboard;

  /// The daily streak, once the server has said. Shown as a flame beside the
  /// title when there is one to show.
  final int? streak;

  /// Opens the streak. The flame is its own tap target, like the rank.
  final VoidCallback? onOpenStreak;

  const DailyCard({
    super.key,
    required this.played,
    required this.stars,
    required this.unavailable,
    required this.rank,
    required this.onOpenDaily,
    required this.onOpenLeaderboard,
    this.streak,
    this.onOpenStreak,
  });

  @override
  Widget build(BuildContext context) {
    final white = Toy.ui(13, color: Colors.white);
    final l10n = context.l10n;

    // Unavailable still opens the challenge screen, which owns the retry.
    // A dead card would leave the player no way to ask again.
    final Widget detail = switch ((unavailable, played)) {
      (true, _) => Text(l10n.dailyCardUnavailable, style: white),
      (_, true) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l10n.dailyCardSolved, style: white),
          const SizedBox(width: 6),
          ToyStars(earned: stars ?? 0, size: 14, spacing: 1),
          const SizedBox(width: 6),
          Flexible(
            child: _Countdown(message: l10n.dailyCardNextIn, style: white),
          ),
        ],
      ),
      // Loading and not-yet-played both have a live clock: it counts to the
      // server's rollover, not to anything the fetch decides.
      _ => _Countdown(message: l10n.dailyCardEndsIn, style: white),
    };

    final winter = activeSeason() != null;
    final card = ToyBox(
      color: Toy.blue,
      radius: 22,
      shadow: 5,
      padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // No number after it. The server has no daily index to
                // report, and a count invented on the client would disagree
                // with the challenge screen the moment either one changed.
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        l10n.dailyTitle,
                        style: Toy.display(
                          21,
                          color: Colors.white,
                          height: 1.1,
                        ),
                      ),
                    ),
                    if ((streak ?? 0) > 0) ...[
                      const SizedBox(width: 8),
                      _StreakChip(streak: streak!, onPressed: onOpenStreak),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                detail,
              ],
            ),
          ),
          const SizedBox(width: 10),
          _RankSticker(rank: rank, onPressed: onOpenLeaderboard),
        ],
      ),
    );

    return Pressable(
      onPressed: onOpenDaily,
      semanticLabel: l10n.dailyCardSemantic,
      // In a season the card wears snow: a cap on its top edge and flakes
      // behind the text. Static, and drawn inside the card's own box, so the
      // hub's layout is the same in every season.
      child: winter
          ? Stack(
              children: [
                card,
                // Flakes stop short of the rank sticker, so none lands on it.
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  right: 120,
                  child: IgnorePointer(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(22),
                      child: const CustomPaint(
                        painter: SnowflakesPainter(count: 14, opacity: 0.35),
                      ),
                    ),
                  ),
                ),
                const Positioned(
                  left: 14,
                  right: 14,
                  top: 1,
                  height: 16,
                  child: IgnorePointer(
                    child: CustomPaint(painter: SnowCapPainter(depth: 12)),
                  ),
                ),
              ],
            )
          : card,
    );
  }
}

/// The flame and the day count, on a white pill.
class _StreakChip extends StatelessWidget {
  final int streak;
  final VoidCallback? onPressed;

  const _StreakChip({required this.streak, required this.onPressed});

  @override
  Widget build(BuildContext context) => Pressable(
    onPressed: onPressed,
    semanticLabel: context.l10n.dailyStreakDays(streak),
    child: ToyBox(
      color: Toy.card,
      radius: 12,
      shadow: 2,
      padding: const EdgeInsets.fromLTRB(6, 2, 8, 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const StreakFlame(size: 16),
          const SizedBox(width: 4),
          Text('$streak', style: Toy.numbers(13)),
        ],
      ),
    ),
  );
}

/// RANK, tilted, and its own tap target: the card opens the challenge and the
/// sticker opens the boards, as the two figures did on the old hub.
class _RankSticker extends StatelessWidget {
  final int? rank;
  final VoidCallback onPressed;

  const _RankSticker({required this.rank, required this.onPressed});

  @override
  Widget build(BuildContext context) => Pressable(
    onPressed: onPressed,
    semanticLabel: rank == null
        ? context.l10n.dailyRankSemantic
        : context.l10n.dailyRankSemanticRanked(rank!),
    child: ToySticker(
      color: Toy.yellow,
      angle: 4,
      shadow: 0,
      radius: 14,
      padding: const EdgeInsets.fromLTRB(12, 5, 12, 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            context.l10n.dailyRankSticker,
            style: Toy.ui(11, weight: FontWeight.w800),
          ),
          // An em dash is the honest answer to every reason there is no
          // position, and it keeps the sticker the same size either way.
          Text(
            rank == null ? '—' : context.l10n.hubRankNumber(rank!),
            style: Toy.display(22),
          ),
        ],
      ),
    ),
  );
}

/// How long today's board has left, ticking.
///
/// Counts to the next UTC midnight, because that is when the SERVER rolls the
/// board over. A local-midnight countdown would hit zero at the wrong moment
/// for everybody outside UTC and read as broken.
///
/// Its own widget so the per-second rebuild is confined to eight characters
/// rather than dragging the hub through a frame.
class _Countdown extends StatefulWidget {
  /// The sentence around the clock, e.g. "ends in {time}". The clock is set
  /// in tabular figures, so the sentence is split around it.
  final String Function(String time) message;
  final TextStyle style;

  const _Countdown({required this.message, required this.style});

  @override
  State<_Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<_Countdown> {
  Timer? _tick;
  late Duration _left = _remaining();

  static Duration _remaining() {
    final now = DateTime.now().toUtc();
    final midnight = DateTime.utc(now.year, now.month, now.day + 1);
    return midnight.difference(now);
  }

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _left = _remaining());
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String two(int v) => v.toString().padLeft(2, '0');
    final clock =
        '${two(_left.inHours)}:${two(_left.inMinutes % 60)}'
        ':${two(_left.inSeconds % 60)}';

    // The translated sentence may put the clock anywhere in it, so it is
    // built around a marker and cut there.
    const marker = '\u{E000}';
    final sentence = widget.message(marker);
    final at = sentence.indexOf(marker);
    final before = at < 0 ? sentence : sentence.substring(0, at);
    final after = at < 0 ? '' : sentence.substring(at + marker.length);

    // Its own layer, so a tick once a second repaints eight characters and
    // not the hub around them.
    return RepaintBoundary(
      child: Text.rich(
        TextSpan(
          text: before,
          children: [
            TextSpan(
              text: clock,
              style: Toy.numbers(13, color: widget.style.color ?? Toy.ink),
            ),
            if (after.isNotEmpty) TextSpan(text: after),
          ],
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: widget.style,
      ),
    );
  }
}
