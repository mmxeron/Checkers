import '../models/game_mode.dart';
import '../models/move.dart';
import '../models/piece.dart';
import '../models/player_color.dart';
import '../models/position.dart';
import '../models/rule_mode.dart';

typedef Board = List<List<Piece?>>;

class MoveResult {
  const MoveResult({
    required this.board,
    required this.movedPiece,
    required this.capturedPiece,
    required this.wasPromoted,
    required this.mustContinueJump,
    required this.nextForcedJumpOrigin,
  });

  final Board board;
  final Piece movedPiece;
  final Piece? capturedPiece;
  final bool wasPromoted;

  /// True when a capture landed on a square that has another immediate jump
  /// available in the same turn.
  final bool mustContinueJump;

  /// Position the current player must continue jumping from, or null if the
  /// turn passes to the opponent.
  final Position? nextForcedJumpOrigin;
}

/// Pure Dart rules engine supporting both:
/// - [RuleMode.myanmar] (Spanish-style 8x8 draughts / ကျားကွက်):
///   flying kings, forward-only man captures, immediate piece removal during
///   multi-jumps, maximum-capture enforcement, and end-of-turn crowning.
/// - [RuleMode.international] (classic 8x8 American/English checkers):
///   existing shipped rules preserved without behavior changes.
class CheckersEngine {
  static const int boardSize = 8;

  /// International draw threshold: 40 moves per player (80 half-moves).
  static const int internationalDrawHalfMoveLimit = 80;

  /// Myanmar draw threshold: 25 consecutive king-only moves per side (50 half-moves).
  static const int myanmarDrawHalfMoveLimit = 50;

  static int drawHalfMoveLimitFor(RuleMode ruleMode) =>
      ruleMode == RuleMode.myanmar
          ? myanmarDrawHalfMoveLimit
          : internationalDrawHalfMoveLimit;

  static const List<(int, int)> _kingDirections = [
    (-1, -1),
    (-1, 1),
    (1, -1),
    (1, 1),
  ];

  /// Creates the initial 8x8 board with 12 Black pieces on rows 0..2 and
  /// 12 Red pieces on rows 5..7, placed strictly on dark squares.
  static Board createInitialBoard() {
    final Board board = List.generate(
      boardSize,
      (_) => List<Piece?>.filled(boardSize, null),
    );

    int blackIndex = 0;
    for (int row = 0; row < 3; row++) {
      for (int col = 0; col < boardSize; col++) {
        if ((row + col).isOdd) {
          board[row][col] = Piece(
            id: 'b_$blackIndex',
            color: PlayerColor.black,
          );
          blackIndex++;
        }
      }
    }

    int redIndex = 0;
    for (int row = 5; row < boardSize; row++) {
      for (int col = 0; col < boardSize; col++) {
        if ((row + col).isOdd) {
          board[row][col] = Piece(
            id: 'r_$redIndex',
            color: PlayerColor.red,
          );
          redIndex++;
        }
      }
    }

    return board;
  }

  static Board cloneBoard(Board board) {
    return List.generate(
      boardSize,
      (row) => List<Piece?>.from(board[row]),
    );
  }

  static List<(int, int)> _directionsForPiece(Piece piece) {
    if (piece.isKing) {
      return _kingDirections;
    }
    final int dr = piece.color.forwardRowDelta;
    return [(dr, -1), (dr, 1)];
  }

  static bool _inBounds(int row, int col) =>
      row >= 0 && row < boardSize && col >= 0 && col < boardSize;

  /// Returns all immediate single-step capture jumps for the piece at [origin]
  /// under the specified [ruleMode].
  static List<Move> getPieceCaptures(
    Board board,
    Position origin, {
    RuleMode ruleMode = RuleMode.international,
  }) {
    final Piece? piece = board[origin.row][origin.col];
    if (piece == null) return const [];

    if (ruleMode == RuleMode.myanmar && piece.isKing) {
      return _getFlyingKingCaptures(board, origin, piece);
    }

    final List<Move> captures = [];
    for (final (dr, dc) in _directionsForPiece(piece)) {
      final int midRow = origin.row + dr;
      final int midCol = origin.col + dc;
      final int destRow = origin.row + dr * 2;
      final int destCol = origin.col + dc * 2;

      if (!_inBounds(destRow, destCol)) continue;

      final Piece? middlePiece = board[midRow][midCol];
      final Piece? destPiece = board[destRow][destCol];

      if (middlePiece != null &&
          middlePiece.color != piece.color &&
          destPiece == null) {
        captures.add(
          Move(
            from: origin,
            to: Position(destRow, destCol),
            capturedPosition: Position(midRow, midCol),
          ),
        );
      }
    }

    return captures;
  }

  /// Flying king capture generator for Myanmar mode:
  /// Scans along each diagonal for the first enemy piece (with all squares
  /// between king and enemy empty) and emits every empty landing square beyond
  /// that enemy until another piece or board edge is reached.
  static List<Move> _getFlyingKingCaptures(
    Board board,
    Position origin,
    Piece king,
  ) {
    final List<Move> captures = [];
    for (final (dr, dc) in _kingDirections) {
      int r = origin.row + dr;
      int c = origin.col + dc;

      while (_inBounds(r, c) && board[r][c] == null) {
        r += dr;
        c += dc;
      }

      if (!_inBounds(r, c)) continue;

      final Piece? obstacle = board[r][c];
      if (obstacle == null || obstacle.color == king.color) {
        // Own piece blocks the ray.
        continue;
      }

      final Position enemyPos = Position(r, c);
      int landR = r + dr;
      int landC = c + dc;
      while (_inBounds(landR, landC) && board[landR][landC] == null) {
        captures.add(
          Move(
            from: origin,
            to: Position(landR, landC),
            capturedPosition: enemyPos,
          ),
        );
        landR += dr;
        landC += dc;
      }
    }

    return captures;
  }

  /// Returns all non-capturing moves for the piece at [origin] under [ruleMode].
  static List<Move> getPieceSimpleMoves(
    Board board,
    Position origin, {
    RuleMode ruleMode = RuleMode.international,
  }) {
    final Piece? piece = board[origin.row][origin.col];
    if (piece == null) return const [];

    if (ruleMode == RuleMode.myanmar && piece.isKing) {
      final List<Move> slides = [];
      for (final (dr, dc) in _kingDirections) {
        int r = origin.row + dr;
        int c = origin.col + dc;
        while (_inBounds(r, c) && board[r][c] == null) {
          slides.add(Move(from: origin, to: Position(r, c)));
          r += dr;
          c += dc;
        }
      }
      return slides;
    }

    final List<Move> moves = [];
    for (final (dr, dc) in _directionsForPiece(piece)) {
      final int destRow = origin.row + dr;
      final int destCol = origin.col + dc;

      if (!_inBounds(destRow, destCol)) continue;

      if (board[destRow][destCol] == null) {
        moves.add(Move(from: origin, to: Position(destRow, destCol)));
      }
    }

    return moves;
  }

  /// Depth-first search returning all complete capture sequences starting from
  /// [origin] in Myanmar mode. Captured pieces are removed immediately after
  /// each jump (freeing squares and preventing double-jumping the same piece),
  /// and promotion is deferred until the sequence ends.
  static List<List<Move>> _collectMyanmarCaptureSequences(
    Board board,
    Position origin,
    Piece movingPiece,
  ) {
    final List<Move> immediateCaptures = getPieceCaptures(
      board,
      origin,
      ruleMode: RuleMode.myanmar,
    );
    if (immediateCaptures.isEmpty) return const [];

    final List<List<Move>> sequences = [];
    for (final Move step in immediateCaptures) {
      final Board nextBoard = cloneBoard(board);
      nextBoard[step.from.row][step.from.col] = null;
      if (step.capturedPosition != null) {
        nextBoard[step.capturedPosition!.row][step.capturedPosition!.col] =
            null;
      }
      // Keep movingPiece unchanged (do not promote mid-sequence).
      nextBoard[step.to.row][step.to.col] = movingPiece;

      final List<List<Move>> continuations = _collectMyanmarCaptureSequences(
        nextBoard,
        step.to,
        movingPiece,
      );

      if (continuations.isEmpty) {
        sequences.add(<Move>[step]);
      } else {
        for (final List<Move> tail in continuations) {
          sequences.add(<Move>[step, ...tail]);
        }
      }
    }

    return sequences;
  }

  /// Returns all maximal-length capture sequences for [player] in Myanmar mode.
  static List<List<Move>> getMyanmarMaximalCaptureSequences(
    Board board,
    PlayerColor player, {
    Position? forcedJumpOrigin,
  }) {
    final List<List<Move>> allSequences = [];

    if (forcedJumpOrigin != null) {
      final Piece? piece = board[forcedJumpOrigin.row][forcedJumpOrigin.col];
      if (piece == null || piece.color != player) return const [];
      allSequences.addAll(
        _collectMyanmarCaptureSequences(board, forcedJumpOrigin, piece),
      );
    } else {
      for (int row = 0; row < boardSize; row++) {
        for (int col = 0; col < boardSize; col++) {
          final Piece? piece = board[row][col];
          if (piece == null || piece.color != player) continue;
          allSequences.addAll(
            _collectMyanmarCaptureSequences(board, Position(row, col), piece),
          );
        }
      }
    }

    if (allSequences.isEmpty) return const [];

    int maxLength = 0;
    for (final List<Move> seq in allSequences) {
      if (seq.length > maxLength) maxLength = seq.length;
    }

    return allSequences
        .where((List<Move> seq) => seq.length == maxLength)
        .toList(growable: false);
  }

  /// Returns the distinct legal first-step capture moves that belong to a
  /// maximal capture sequence in Myanmar mode.
  static List<Move> getMyanmarMaximalCaptureFirstSteps(
    Board board,
    PlayerColor player, {
    Position? forcedJumpOrigin,
  }) {
    final List<List<Move>> maximal = getMyanmarMaximalCaptureSequences(
      board,
      player,
      forcedJumpOrigin: forcedJumpOrigin,
    );
    if (maximal.isEmpty) return const [];

    final Set<Move> seen = <Move>{};
    final List<Move> firstSteps = [];
    for (final List<Move> seq in maximal) {
      if (seen.add(seq.first)) {
        firstSteps.add(seq.first);
      }
    }
    return firstSteps;
  }

  /// Returns all legal moves for [player] under [ruleMode].
  ///
  /// - In [RuleMode.international]: enforces multi-jump continuation and
  ///   mandatory captures (any capture is legal).
  /// - In [RuleMode.myanmar]: enforces multi-jump continuation and the
  ///   maximum-capture rule (only first steps of maximal-length capture
  ///   sequences are legal), unless [allowNonCaptureForPenalty] is true for
  ///   the optional "Missed capture penalty" house rule.
  static List<Move> getLegalMoves(
    Board board,
    PlayerColor player, {
    Position? forcedJumpOrigin,
    RuleMode ruleMode = RuleMode.international,
    bool allowNonCaptureForPenalty = false,
  }) {
    if (ruleMode == RuleMode.myanmar) {
      if (forcedJumpOrigin != null) {
        return getMyanmarMaximalCaptureFirstSteps(
          board,
          player,
          forcedJumpOrigin: forcedJumpOrigin,
        );
      }

      final List<Move> maximalCaptures =
          getMyanmarMaximalCaptureFirstSteps(board, player);
      if (maximalCaptures.isNotEmpty && !allowNonCaptureForPenalty) {
        return maximalCaptures;
      }

      final List<Move> allMoves = [];
      for (int row = 0; row < boardSize; row++) {
        for (int col = 0; col < boardSize; col++) {
          final Piece? piece = board[row][col];
          if (piece == null || piece.color != player) continue;
          final Position pos = Position(row, col);
          if (allowNonCaptureForPenalty) {
            allMoves.addAll(
              getPieceCaptures(board, pos, ruleMode: RuleMode.myanmar),
            );
          }
          allMoves.addAll(
            getPieceSimpleMoves(board, pos, ruleMode: RuleMode.myanmar),
          );
        }
      }
      return allMoves;
    }

    // International mode (unchanged shipped behavior).
    if (forcedJumpOrigin != null) {
      final Piece? piece = board[forcedJumpOrigin.row][forcedJumpOrigin.col];
      if (piece == null || piece.color != player) {
        return const [];
      }
      return getPieceCaptures(
        board,
        forcedJumpOrigin,
        ruleMode: RuleMode.international,
      );
    }

    final List<Move> captures = [];
    final List<Move> simpleMoves = [];

    for (int row = 0; row < boardSize; row++) {
      for (int col = 0; col < boardSize; col++) {
        final Piece? piece = board[row][col];
        if (piece == null || piece.color != player) continue;

        final Position pos = Position(row, col);
        final List<Move> pieceCaptures = getPieceCaptures(
          board,
          pos,
          ruleMode: RuleMode.international,
        );
        if (pieceCaptures.isNotEmpty) {
          captures.addAll(pieceCaptures);
        } else if (captures.isEmpty) {
          simpleMoves.addAll(
            getPieceSimpleMoves(
              board,
              pos,
              ruleMode: RuleMode.international,
            ),
          );
        }
      }
    }

    return captures.isNotEmpty ? captures : simpleMoves;
  }

  /// Applies [move] to a cloned copy of [board] and determines multi-jump
  /// state transitions and king promotion according to [ruleMode].
  static MoveResult applyMove(
    Board board,
    Move move, {
    RuleMode ruleMode = RuleMode.international,
  }) {
    final Board nextBoard = cloneBoard(board);
    final Piece? movingPiece = nextBoard[move.from.row][move.from.col];
    if (movingPiece == null) {
      throw StateError('No piece at ${move.from} to apply $move.');
    }

    nextBoard[move.from.row][move.from.col] = null;

    Piece? capturedPiece;
    if (move.capturedPosition != null) {
      final Position cap = move.capturedPosition!;
      capturedPiece = nextBoard[cap.row][cap.col];
      nextBoard[cap.row][cap.col] = null;
    }

    if (ruleMode == RuleMode.myanmar) {
      // Place unpromoted piece first so follow-up capture check uses its
      // current rank (a piece is only crowned if its turn ENDS on kingRow).
      nextBoard[move.to.row][move.to.col] = movingPiece;

      bool mustContinueJump = false;
      Position? nextForcedJumpOrigin;
      if (move.isCapture) {
        final List<Move> followUpCaptures = getPieceCaptures(
          nextBoard,
          move.to,
          ruleMode: RuleMode.myanmar,
        );
        if (followUpCaptures.isNotEmpty) {
          mustContinueJump = true;
          nextForcedJumpOrigin = move.to;
        }
      }

      // Crowning occurs ONLY when the move/sequence terminates on kingRow.
      final bool shouldPromote = !mustContinueJump &&
          !movingPiece.isKing &&
          move.to.row == movingPiece.color.kingRow;
      final Piece finalPiece =
          shouldPromote ? movingPiece.promote() : movingPiece;
      nextBoard[move.to.row][move.to.col] = finalPiece;

      return MoveResult(
        board: nextBoard,
        movedPiece: finalPiece,
        capturedPiece: capturedPiece,
        wasPromoted: shouldPromote,
        mustContinueJump: mustContinueJump,
        nextForcedJumpOrigin: nextForcedJumpOrigin,
      );
    }

    // International mode (unchanged shipped behavior).
    final bool shouldPromote =
        !movingPiece.isKing && move.to.row == movingPiece.color.kingRow;
    final Piece finalPiece =
        shouldPromote ? movingPiece.promote() : movingPiece;
    nextBoard[move.to.row][move.to.col] = finalPiece;

    bool mustContinueJump = false;
    Position? nextForcedJumpOrigin;
    if (move.isCapture && !shouldPromote) {
      final List<Move> followUpCaptures = getPieceCaptures(
        nextBoard,
        move.to,
        ruleMode: RuleMode.international,
      );
      if (followUpCaptures.isNotEmpty) {
        mustContinueJump = true;
        nextForcedJumpOrigin = move.to;
      }
    }

    return MoveResult(
      board: nextBoard,
      movedPiece: finalPiece,
      capturedPiece: capturedPiece,
      wasPromoted: shouldPromote,
      mustContinueJump: mustContinueJump,
      nextForcedJumpOrigin: nextForcedJumpOrigin,
    );
  }

  /// Applies a full multi-step sequence of moves in one call (useful for
  /// testing and evaluating complete Myanmar capture sequences).
  /// In Myanmar mode, crowning is evaluated only at the final landing square.
  static MoveResult applySequence(
    Board board,
    List<Move> moves, {
    RuleMode ruleMode = RuleMode.myanmar,
  }) {
    if (moves.isEmpty) {
      throw ArgumentError('Move sequence cannot be empty.');
    }

    Board currentBoard = cloneBoard(board);
    Piece? lastCaptured;
    late Piece finalPiece;

    for (int i = 0; i < moves.length; i++) {
      final Move move = moves[i];
      final Piece? moving = currentBoard[move.from.row][move.from.col];
      if (moving == null) {
        throw StateError('No piece at ${move.from} during sequence step $i.');
      }

      currentBoard[move.from.row][move.from.col] = null;
      if (move.capturedPosition != null) {
        final Position cap = move.capturedPosition!;
        lastCaptured = currentBoard[cap.row][cap.col];
        currentBoard[cap.row][cap.col] = null;
      }

      final bool isLastStep = i == moves.length - 1;
      final bool shouldPromote = isLastStep &&
          !moving.isKing &&
          move.to.row == moving.color.kingRow;
      finalPiece = shouldPromote ? moving.promote() : moving;
      currentBoard[move.to.row][move.to.col] = finalPiece;

      if (isLastStep) {
        return MoveResult(
          board: currentBoard,
          movedPiece: finalPiece,
          capturedPiece: lastCaptured,
          wasPromoted: shouldPromote,
          mustContinueJump: false,
          nextForcedJumpOrigin: null,
        );
      }
    }

    throw StateError('Unreachable');
  }

  static int countPieces(Board board, PlayerColor color) {
    int count = 0;
    for (int row = 0; row < boardSize; row++) {
      for (int col = 0; col < boardSize; col++) {
        if (board[row][col]?.color == color) {
          count++;
        }
      }
    }
    return count;
  }

  /// Evaluates win, loss, or draw conditions before [nextPlayer]'s turn.
  static GameStatus evaluateGameStatus(
    Board board,
    PlayerColor nextPlayer, {
    int halfMovesWithoutProgress = 0,
    RuleMode ruleMode = RuleMode.international,
  }) {
    final int redCount = countPieces(board, PlayerColor.red);
    final int blackCount = countPieces(board, PlayerColor.black);

    if (redCount == 0) return GameStatus.blackWon;
    if (blackCount == 0) return GameStatus.redWon;

    final List<Move> legalMoves = getLegalMoves(
      board,
      nextPlayer,
      ruleMode: ruleMode,
    );
    if (legalMoves.isEmpty) {
      return nextPlayer == PlayerColor.red
          ? GameStatus.blackWon
          : GameStatus.redWon;
    }

    if (halfMovesWithoutProgress >= drawHalfMoveLimitFor(ruleMode)) {
      return GameStatus.draw;
    }

    return GameStatus.playing;
  }
}
