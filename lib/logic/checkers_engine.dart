import '../models/game_mode.dart';
import '../models/move.dart';
import '../models/piece.dart';
import '../models/player_color.dart';
import '../models/position.dart';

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
  /// available and the piece was not just promoted to King.
  final bool mustContinueJump;

  /// Position the current player must continue jumping from, or null if the
  /// turn passes to the opponent.
  final Position? nextForcedJumpOrigin;
}

/// Pure Dart rules engine for 8x8 American/English Checkers (Draughts).
class CheckersEngine {
  static const int boardSize = 8;

  /// Standard draw threshold: 40 moves per player (80 plies) with no capture
  /// and no regular (non-king) piece advancement.
  static const int drawHalfMoveLimit = 80;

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

  /// Returns all immediate capture jumps available for the piece at [origin].
  static List<Move> getPieceCaptures(Board board, Position origin) {
    final Piece? piece = board[origin.row][origin.col];
    if (piece == null) return const [];

    final List<Move> captures = [];
    for (final (dr, dc) in _directionsForPiece(piece)) {
      final int midRow = origin.row + dr;
      final int midCol = origin.col + dc;
      final int destRow = origin.row + dr * 2;
      final int destCol = origin.col + dc * 2;

      if (destRow < 0 ||
          destRow >= boardSize ||
          destCol < 0 ||
          destCol >= boardSize) {
        continue;
      }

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

  /// Returns all non-capturing single-step diagonal moves for the piece at [origin].
  static List<Move> getPieceSimpleMoves(Board board, Position origin) {
    final Piece? piece = board[origin.row][origin.col];
    if (piece == null) return const [];

    final List<Move> moves = [];
    for (final (dr, dc) in _directionsForPiece(piece)) {
      final int destRow = origin.row + dr;
      final int destCol = origin.col + dc;

      if (destRow < 0 ||
          destRow >= boardSize ||
          destCol < 0 ||
          destCol >= boardSize) {
        continue;
      }

      if (board[destRow][destCol] == null) {
        moves.add(Move(from: origin, to: Position(destRow, destCol)));
      }
    }

    return moves;
  }

  /// Returns all legal moves for [player], enforcing:
  /// 1. Multi-jump continuation: if [forcedJumpOrigin] is set, only captures
  ///    from that specific piece are legal.
  /// 2. Mandatory captures: if any capture exists for [player], non-capturing
  ///    moves are excluded.
  static List<Move> getLegalMoves(
    Board board,
    PlayerColor player, {
    Position? forcedJumpOrigin,
  }) {
    if (forcedJumpOrigin != null) {
      final Piece? piece = board[forcedJumpOrigin.row][forcedJumpOrigin.col];
      if (piece == null || piece.color != player) {
        return const [];
      }
      return getPieceCaptures(board, forcedJumpOrigin);
    }

    final List<Move> captures = [];
    final List<Move> simpleMoves = [];

    for (int row = 0; row < boardSize; row++) {
      for (int col = 0; col < boardSize; col++) {
        final Piece? piece = board[row][col];
        if (piece == null || piece.color != player) continue;

        final Position pos = Position(row, col);
        final List<Move> pieceCaptures = getPieceCaptures(board, pos);
        if (pieceCaptures.isNotEmpty) {
          captures.addAll(pieceCaptures);
        } else if (captures.isEmpty) {
          // Only collect simple moves while no captures have been discovered.
          simpleMoves.addAll(getPieceSimpleMoves(board, pos));
        }
      }
    }

    return captures.isNotEmpty ? captures : simpleMoves;
  }

  /// Applies [move] to a cloned copy of [board] and determines multi-jump
  /// state transitions and king promotion.
  static MoveResult applyMove(Board board, Move move) {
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

    final bool shouldPromote =
        !movingPiece.isKing && move.to.row == movingPiece.color.kingRow;
    final Piece finalPiece =
        shouldPromote ? movingPiece.promote() : movingPiece;
    nextBoard[move.to.row][move.to.col] = finalPiece;

    // Multi-jump state transition:
    // If this move was a capture AND the piece was not just promoted to King
    // (standard American/English Checkers ends the turn upon crowning), check
    // whether another capture is immediately available from the landing square.
    bool mustContinueJump = false;
    Position? nextForcedJumpOrigin;
    if (move.isCapture && !shouldPromote) {
      final List<Move> followUpCaptures = getPieceCaptures(nextBoard, move.to);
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
  }) {
    final int redCount = countPieces(board, PlayerColor.red);
    final int blackCount = countPieces(board, PlayerColor.black);

    if (redCount == 0) return GameStatus.blackWon;
    if (blackCount == 0) return GameStatus.redWon;

    final List<Move> legalMoves = getLegalMoves(board, nextPlayer);
    if (legalMoves.isEmpty) {
      return nextPlayer == PlayerColor.red
          ? GameStatus.blackWon
          : GameStatus.redWon;
    }

    if (halfMovesWithoutProgress >= drawHalfMoveLimit) {
      return GameStatus.draw;
    }

    return GameStatus.playing;
  }
}
