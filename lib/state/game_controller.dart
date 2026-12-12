/// The game's decision layer. All rules reach the UI through here.
///
/// Widgets call [tapTube], [undo], [restart]; they never touch `rules.dart` or
/// the solver. That is the layering rule `tool/check_layering.dart` enforces,
/// and it is why every interaction below is testable without pumping a widget.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/board.dart';
import '../engine/level.dart';
import '../engine/move.dart';
import '../engine/rules.dart';
import '../services/analytics/analytics_service.dart';
import '../services/analytics/pending_abandon.dart';
import '../services/haptics/haptics_service.dart';
import 'game_state.dart';
import 'onboarding.dart' show isUntimedLevel;
import 'providers.dart';

/// Outcome of a tap, so callers know what actually happened without diffing
/// state. The screen uses it to fire haptics and analytics.
enum TapOutcome {
  /// Nothing happened — an empty tube, or the level is already finished.
  ignored,

  /// A tube's top run was lifted.
  selected,

  /// The lifted run was put back down.
  deselected,

  /// Selection moved to a different tube.
  reselected,

  /// A pour happened.
  poured,

  /// The pour finished the destination tube.
  pouredAndCompleted,
}

class GameController extends Notifier<GameState?> {
  int _pourSequence = 0;

  /// Identifies the current spell of play, and is bumped whenever it ends.
  ///
  /// The controller OUTLIVES THE BOARD SCREEN — it is a global provider, so a
  /// player who backs out mid-solve leaves a live controller holding the
  /// position they walked away from. Without a way to say "that session is
  /// over", a hint that finished solving afterwards was applied to that
  /// position, reported success, and was charged for; the board it decorated
  /// was never on screen again, because reopening a level starts a fresh one.
  ///
  /// A counter rather than a flag: an answer has to be matched against the
  /// session it was asked in, not merely against "is anything running".
  int _session = 0;

  /// Levels opened this session, so `is_retry` on `level_start` is honest.
  final Set<int> _seenLevels = {};

  /// True once the current level's terminal event (complete or abandon) has
  /// been logged. Guards against double-counting when a level ends and the app
  /// is then backgrounded.
  bool _terminalLogged = false;

  /// Which kind of board is being played, stamped on every funnel event.
  PlayMode _mode = PlayMode.campaign;

  /// This board has no clock (an early campaign level, see
  /// [isUntimedLevel]). Held here rather than in the screen so that every
  /// path that resumes the clock (app resume, the end of an ad, skipping the
  /// guide) is refused in one place.
  bool _untimed = false;

  /// Whether the current board runs without a clock.
  bool get isUntimed => _untimed;

  /// The abandon parked by backgrounding, waiting to see if the player comes
  /// back. See pending_abandon.dart.
  LevelAbandon? _parkedAbandon;

  @override
  GameState? build() => null;

  /// The session a request should be answered into.
  int get sessionId => _session;

  /// Whether [session] is still the one being played.
  bool isCurrentSession(int session) => session == _session;

  /// Ends the current spell of play, so nothing in flight can still land.
  ///
  /// Called when the board screen goes away, by whichever route — the back
  /// affordance, or plain disposal. Touches NOTHING but the counter on
  /// purpose: disposal is exactly when reading `state` or `ref` can throw, and
  /// a settlement path that throws while tidying up is worse than the bug it
  /// was added to fix.
  void endSession() => _session++;

  AnalyticsService get _analytics => ref.read(analyticsServiceProvider);

  HapticsService get _haptics => ref.read(hapticsServiceProvider);

  /// Opens [level] for play.
  ///
  /// [mode] says which kind of board it is. Everything that is not the
  /// campaign must say so, or its boards land in the campaign's funnel.
  void startLevel(
    Level level, {
    required int levelSetVersion,
    PlayMode mode = PlayMode.campaign,
  }) {
    // A parked abandon still here means the player never came back to that
    // board before opening another, so it really was abandoned.
    _sendParkedAbandon();
    _mode = mode;
    // Seen-levels is per mode: a daily's board id says nothing about the
    // campaign level with the same number.
    final isRetry = !_seenLevels.add(
      level.id * PlayMode.values.length + mode.index,
    );
    _terminalLogged = false;
    // A new board is a new session: an answer asked for on the previous one
    // must not arrive and decorate this one.
    _session++;
    _untimed = mode == PlayMode.campaign && isUntimedLevel(level.id);
    final fresh = GameState.fresh(
      level: level,
      levelSetVersion: levelSetVersion,
      now: DateTime.now(),
      isRetry: isRetry,
    );
    state = _untimed ? fresh.copyWith(runningSince: () => null) : fresh;

    _analytics.log(
      LevelStart(
        levelId: level.id,
        levelSetVersion: levelSetVersion,
        colorCount: level.colorCount,
        minMoves: level.minMoves,
        isRetry: isRetry,
        mode: mode,
      ),
    );
  }

  /// The single board interaction.
  ///
  /// Tap an unselected tube to lift its top run; tap a legal destination to
  /// pour. TAPPING THE SELECTED TUBE PUTS IT BACK DOWN — without that, a player
  /// who changes their mind has to either waste a move or reach for undo, which
  /// is the most common miss in this genre.
  ///
  /// Tapping an ILLEGAL destination that holds balls moves the selection there
  /// rather than just cancelling. Someone tapping a full tube almost always
  /// means "pick that one up instead", and making them tap twice for it is
  /// friction with no upside.
  TapOutcome tapTube(int index) {
    final current = state;
    if (current == null || current.isWon) return TapOutcome.ignored;
    if (index < 0 || index >= current.board.tubeCount) {
      return TapOutcome.ignored;
    }

    final selected = current.selectedTube;

    // A hint on screen survives the player picking up the run it points at.
    // Tapping the hinted source is the natural first half of following it; it
    // used to clear the hint, so a hint paid for with a video vanished on
    // the very tap that obeyed it.
    final hint = current.hintMove;
    Move? Function() keepHintFor(int tube) =>
        () => hint?.from == tube ? hint : null;

    if (selected == null) {
      if (current.board[index].isEmpty) return TapOutcome.ignored;
      state = current.copyWith(
        selectedTube: () => index,
        hintMove: keepHintFor(index),
      );
      _haptics.selection();
      return TapOutcome.selected;
    }

    if (selected == index) {
      state = current.copyWith(selectedTube: () => null);
      _haptics.selection();
      return TapOutcome.deselected;
    }

    if (!canMove(current.board, selected, index)) {
      if (current.board[index].isEmpty) {
        state = current.copyWith(selectedTube: () => null);
        return TapOutcome.deselected;
      }
      // Picking up a different run leaves the hint behind: its arrow would
      // otherwise point at a tube this run may not even fit.
      state = current.copyWith(
        selectedTube: () => index,
        hintMove: keepHintFor(index),
      );
      _haptics.selection();
      return TapOutcome.reselected;
    }

    return _pour(current, Move(selected, index));
  }

  TapOutcome _pour(GameState current, Move move) {
    final sourceBefore = current.board[move.from];
    final destBefore = current.board[move.to];
    final result = applyMove(current.board, move);

    _pourSequence++;
    state = current.copyWith(
      board: result.board,
      undoStack: [...current.undoStack, current.board],
      movesUsed: current.movesUsed + 1,
      selectedTube: () => null,
      hintMove: () => null,
      pour: () => PourEvent(
        sequence: _pourSequence,
        move: move,
        ballsMoved: result.ballsMoved,
        color: result.color,
        sourceTopSlot: sourceBefore.length - 1,
        destBaseSlot: destBefore.length,
        completedDestination: result.completedDestination,
      ),
    );

    // No haptic here on purpose: the board view fires one per BALL as it
    // touches down, so the feedback lands with the ball rather than at the
    // moment the move was decided.
    if (state!.isWon) {
      // Stop the clock on the winning move itself, not when the win card
      // finishes animating in — otherwise the score depends on how long the
      // flourish takes to play.
      pauseClock();
      _logComplete();
    }

    return result.completedDestination
        ? TapOutcome.pouredAndCompleted
        : TapOutcome.poured;
  }

  /// Adds one empty tube to this attempt.
  ///
  /// Returns false when the board has moved on since the offer was made — the
  /// level was won, restarted, or already given a tube while a video played.
  /// The caller is expected to have banked whatever was spent BEFORE asking,
  /// because a false here must not cost anybody their video.
  ///
  /// **The undo stack is rewritten, and that is the whole subtlety.** Every
  /// board in the history gets the empty tube too. Without it, one undo hands
  /// back a board with the old tube count and quietly destroys the thing the
  /// player just watched fifteen seconds of advertising for — and the natural
  /// fix, disabling undo after a grant, breaks a rule this game does not bend:
  /// undo is free, unlimited, and never a monetization lever. Rewriting the
  /// history keeps both promises at once.
  ///
  /// The tube is appended, never inserted, so every existing index — the
  /// selection, the pending hint, the pour animation — still points where it
  /// did.
  bool grantExtraTube() {
    final current = state;
    if (current == null ||
        current.extraTubesUsed >= kMaxExtraTubes ||
        current.isWon) {
      return false;
    }

    Board withSpare(Board board) =>
        Board([...board.tubes, Tube(const [], board.capacity)]);

    state = current.copyWith(
      board: withSpare(current.board),
      undoStack: [for (final board in current.undoStack) withSpare(board)],
      extraTubesUsed: current.extraTubesUsed + 1,
      movesFloor: current.movesUsed,
      // The hint pointed at a board that no longer exists, and its move may
      // now be the wrong one entirely.
      hintMove: () => null,
      selectedTube: () => null,
    );

    _haptics.selection();
    return true;
  }

  /// Takes back the last move. Free, unlimited, and never gated behind an ad.
  bool undo() {
    final current = state;
    if (current == null || !current.canUndo) return false;

    final wasStuck = current.isStuck;
    final stack = [...current.undoStack];
    final previous = stack.removeLast();

    state = current.copyWith(
      board: previous,
      undoStack: stack,
      // Never below the count the extra tube was granted at: see
      // GameState.movesFloor.
      movesUsed: current.movesUsed - 1 < current.movesFloor
          ? current.movesFloor
          : current.movesUsed - 1,
      undosUsed: current.undosUsed + 1,
      selectedTube: () => null,
      hintMove: () => null,
      pour: () => null,
    );
    _haptics.selection();

    _analytics.log(
      UndoUsed(
        levelId: current.level.id,
        movesBefore: current.movesUsed,
        fromDeadEnd: wasStuck,
      ),
    );
    return true;
  }

  /// Restarts the current level from its shipped position.
  void restart() {
    final current = state;
    if (current == null) return;

    if (!current.isWon && current.movesUsed > 0) {
      _logAbandon(current, AbandonReason.restarted);
    }

    _terminalLogged = false;
    _session++;
    final fresh = GameState.fresh(
      level: current.level,
      levelSetVersion: current.levelSetVersion,
      now: DateTime.now(),
      isRetry: true,
    );
    // A restart keeps the board's clock rule: an untimed level stays untimed.
    state = _untimed ? fresh.copyWith(runningSince: () => null) : fresh;

    _analytics.log(
      LevelStart(
        levelId: current.level.id,
        levelSetVersion: current.levelSetVersion,
        colorCount: current.level.colorCount,
        minMoves: current.level.minMoves,
        isRetry: true,
        mode: _mode,
      ),
    );
  }

  // ---- the clock -----------------------------------------------------------

  /// Stops the clock and banks the time run so far.
  ///
  /// Idempotent, so the lifecycle observer and an ad callback can both call it
  /// without the second one losing a stretch.
  void pauseClock() {
    final current = state;
    if (current == null || !current.isClockRunning) return;
    state = current.copyWith(
      elapsedBefore: current.elapsedAt(DateTime.now()),
      runningSince: () => null,
    );
  }

  /// Restarts the clock. Never restarts it on a finished level — the time on
  /// a solved board is settled, and resuming it would let a player's score
  /// drift while the win card sits on screen.
  void resumeClock() {
    final current = state;
    if (current == null || current.isClockRunning || current.isWon) return;
    if (_untimed) return;
    state = current.copyWith(runningSince: () => DateTime.now());
  }

  /// Hands back the seconds played since the last call, and marks them as
  /// handed over.
  ///
  /// The caller writes them to the play history. Marking here rather than
  /// there is what makes double counting impossible: two exit paths firing on
  /// the same departure (backgrounding while leaving, say) means the second
  /// one gets zero.
  int takeUnbankedSeconds() {
    final current = state;
    if (current == null) return 0;

    final now = DateTime.now();
    final seconds = current.unbankedSecondsAt(now);
    if (seconds <= 0) return 0;

    state = current.copyWith(bankedSeconds: current.bankedSeconds + seconds);
    return seconds;
  }

  // ---- hint plumbing -------------------------------------------------------

  /// Marks the solver as running. The board stays interactive throughout.
  void setHintPending(bool pending) {
    final current = state;
    if (current == null) return;
    state = current.copyWith(hintPending: pending);
  }

  /// Shows a resolved hint.
  ///
  /// Only called once the solver has actually produced a move. The reward for a
  /// hint is granted by the caller AFTER this succeeds — see the hint
  /// controller for why that ordering is not negotiable.
  void showHint(Move move) {
    final current = state;
    if (current == null) return;
    state = current.copyWith(
      hintMove: () => move,
      hintPending: false,
      hintsUsed: current.hintsUsed + 1,
      selectedTube: () => move.from,
    );
    _haptics.selection();
  }

  void clearHint() {
    final current = state;
    if (current == null) return;
    state = current.copyWith(hintMove: () => null, hintPending: false);
  }

  // ---- funnel --------------------------------------------------------------

  /// Records that the player left this level unfinished.
  ///
  /// [AbandonReason.backgrounded] is the important caller: most people who give
  /// up never press back, they close the app or take a call. A funnel that only
  /// counts clean exits undercounts abandonment on precisely the hard levels it
  /// exists to find.
  void reportAbandon(AbandonReason reason) {
    final current = state;
    if (current == null || current.isWon || _terminalLogged) return;

    if (reason == AbandonReason.backgrounded) {
      // Opened and immediately backgrounded with no move made. That is a
      // session event, not a level abandonment, and counting it would smear
      // noise across every level's funnel.
      if (current.movesUsed == 0) return;
      // PARKED, NOT SENT. Most trips to the background end with the player
      // coming back, and sending now made those runs report an abandon and a
      // completion both. Coming back discards it ([reportResumed]); a process
      // that dies first leaves it on disk for the next launch to send.
      if (_parkedAbandon != null) return;
      final abandon = _abandonFor(current, reason);
      _parkedAbandon = abandon;
      _pendingStore.save(abandon);
      return;
    }

    // Any other ending supersedes a parked one: it is the same run, and this
    // is how it actually ended.
    _discardParkedAbandon();
    _terminalLogged = true;
    _analytics.log(_abandonFor(current, reason));
  }

  /// The player came back to a level they had backgrounded. Whatever was
  /// parked never happened: they are still playing.
  void reportResumed() {
    _discardParkedAbandon();
  }

  PendingAbandonStore get _pendingStore =>
      ref.read(pendingAbandonStoreProvider);

  void _discardParkedAbandon() {
    if (_parkedAbandon == null) return;
    _parkedAbandon = null;
    _pendingStore.clear();
  }

  void _sendParkedAbandon() {
    final parked = _parkedAbandon;
    if (parked == null) return;
    _parkedAbandon = null;
    _pendingStore.clear();
    _analytics.log(parked);
  }

  LevelAbandon _abandonFor(GameState state, AbandonReason reason) =>
      LevelAbandon(
        levelId: state.level.id,
        levelSetVersion: state.levelSetVersion,
        moves: state.movesUsed,
        minMoves: state.level.minMoves,
        durationSeconds: state.elapsedSecondsAt(DateTime.now()),
        reason: reason,
        progress: state.progress,
        mode: _mode,
      );

  void _logAbandon(GameState state, AbandonReason reason) {
    _discardParkedAbandon();
    _terminalLogged = true;
    _analytics.log(_abandonFor(state, reason));
  }

  void _logComplete() {
    final current = state;
    if (current == null || _terminalLogged) return;
    _terminalLogged = true;
    // Won without the resume being reported (it can race the win): the
    // parked abandon is plainly wrong now.
    _discardParkedAbandon();

    _analytics.log(
      LevelComplete(
        levelId: current.level.id,
        levelSetVersion: current.levelSetVersion,
        moves: current.movesUsed,
        minMoves: current.level.minMoves,
        stars: current.stars,
        durationSeconds: current.elapsedSecondsAt(DateTime.now()),
        hintsUsed: current.hintsUsed,
        undosUsed: current.undosUsed,
        mode: _mode,
      ),
    );
  }
}
