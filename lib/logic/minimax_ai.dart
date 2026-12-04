import 'dart:math';

import '../models/difficulty.dart';
import '../models/move.dart';
import '../models/piece.dart';
import '../models/player_color.dart';
import '../models/position.dart';
import 'checkers_engine.dart';

/// Checkers AI powered by Minimax with Alpha-Beta Pruning.
class MinimaxAI {
  MinimaxAI({Random? random}) : _random = random ?? Random();

  final Random _random;

  static const int _winScore = 100000;
  static const int _infinity = 1000000;

  /// Selects the next move for [aiColor] given the current [board],
  /// [difficulty], and optional [forcedJumpOrigin] when continuing a chain jump.
  Move? chooseBestMove({
    required Board board,
    required PlayerColor aiColor,
    required Difficulty difficulty,
    Position? forcedJumpOrigin,
  }) {
    final List<Move> legalMoves = CheckersEngine.getLegalMoves(
      board,
      aiColor,
      forcedJumpOrigin: forcedJumpOrigin,
    );

    if (legalMoves.isEmpty) return null;
    if (legalMoves.length == 1) return legalMoves.first;

    final int maxDepth = difficulty.depth;
    final List<Move> orderedMoves = _orderMoves(board, legalMoves, aiColor);

    int bestScore = -_infinity;
    final List<(Move, int)> scoredMoves = [];

    int alpha = -_infinity;
    const int beta = _infinity;

    for (final Move move in orderedMoves) {
      final MoveResult result = CheckersEngine.applyMove(board, move);

      // Multi-jump state transition in the search tree:
      // If the jump chain continues, the same player (maximizer) keeps the
      // turn from result.nextForcedJumpOrigin without decrementing search depth.
      final int score;
      if (result.mustContinueJump) {
        score = _minimax(
          board: result.board,
          depth: maxDepth,
          alpha: alpha,
          beta: beta,
          isMaximizing: true,
          aiColor: aiColor,
          forcedJumpOrigin: result.nextForcedJumpOrigin,
        );
      } else {
        score = _minimax(
          board: result.board,
          depth: maxDepth - 1,
          alpha: alpha,
          beta: beta,
          isMaximizing: false,
          aiColor: aiColor,
        );
      }

      scoredMoves.add((move, score));
      if (score > bestScore) {
        bestScore = score;
      }
      if (score > alpha) {
        alpha = score;
      }
    }

    // Easy mode introduces slight randomization among near-optimal moves
    // (within 35 heuristic points of the best move) for casual, varied play.
    final int tolerance = difficulty == Difficulty.easy ? 35 : 0;
    final List<Move> candidateMoves = [
      for (final (move, score) in scoredMoves)
        if (score >= bestScore - tolerance) move,
    ];

    return candidateMoves[_random.nextInt(candidateMoves.length)];
  }

  int _minimax({
    required Board board,
    required int depth,
    required int alpha,
    required int beta,
    required bool isMaximizing,
    required PlayerColor aiColor,
    Position? forcedJumpOrigin,
  }) {
    final PlayerColor activePlayer = isMaximizing ? aiColor : aiColor.opponent;
    final List<Move> legalMoves = CheckersEngine.getLegalMoves(
      board,
      activePlayer,
      forcedJumpOrigin: forcedJumpOrigin,
    );

    // Terminal state: active player has no legal moves (loss for activePlayer).
    // Adding/subtracting `depth` encourages faster wins and delays losses.
    if (legalMoves.isEmpty) {
      return isMaximizing ? -_winScore - depth : _winScore + depth;
    }

    // Leaf node reached: evaluate static board heuristic.
    if (depth <= 0) {
      return evaluateBoard(board, aiColor);
    }

    final List<Move> orderedMoves = _orderMoves(board, legalMoves, activePlayer);

    if (isMaximizing) {
      int maxEval = -_infinity;
      for (final Move move in orderedMoves) {
        final MoveResult result = CheckersEngine.applyMove(board, move);
        final int eval = result.mustContinueJump
            ? _minimax(
                board: result.board,
                depth: depth,
                alpha: alpha,
                beta: beta,
                isMaximizing: true,
                aiColor: aiColor,
                forcedJumpOrigin: result.nextForcedJumpOrigin,
              )
            : _minimax(
                board: result.board,
                depth: depth - 1,
                alpha: alpha,
                beta: beta,
                isMaximizing: false,
                aiColor: aiColor,
              );

        if (eval > maxEval) maxEval = eval;
        if (eval > alpha) alpha = eval;
        if (beta <= alpha) break; // Beta cut-off
      }
      return maxEval;
    } else {
      int minEval = _infinity;
      for (final Move move in orderedMoves) {
        final MoveResult result = CheckersEngine.applyMove(board, move);
        final int eval = result.mustContinueJump
            ? _minimax(
                board: result.board,
                depth: depth,
                alpha: alpha,
                beta: beta,
                isMaximizing: false,
                aiColor: aiColor,
                forcedJumpOrigin: result.nextForcedJumpOrigin,
              )
            : _minimax(
                board: result.board,
                depth: depth - 1,
                alpha: alpha,
                beta: beta,
                isMaximizing: true,
                aiColor: aiColor,
              );

        if (eval < minEval) minEval = eval;
        if (eval < beta) beta = eval;
        if (beta <= alpha) break; // Alpha cut-off
      }
      return minEval;
    }
  }

  /// Heuristic board evaluation from [aiColor]'s perspective.
  ///
  /// Combines:
  /// - Material value: Regular piece = 100, King = 175.
  /// - Advancement bonus: Regular pieces earn up to +24 as they approach promotion.
  /// - Center control: Pieces occupying the central 4x4 region earn +10.
  /// - Back-row defense: Regular pieces guarding the home back row earn +12 to
  ///   delay opponent king promotions.
  /// - Edge safety: Pieces along the left/right edges cannot be jumped (+6).
  int evaluateBoard(Board board, PlayerColor aiColor) {
    int score = 0;
    int aiPieces = 0;
    int opponentPieces = 0;

    for (int row = 0; row < CheckersEngine.boardSize; row++) {
      for (int col = 0; col < CheckersEngine.boardSize; col++) {
        final Piece? piece = board[row][col];
        if (piece == null) continue;

        int pieceValue = piece.isKing ? 175 : 100;

        // Advancement bonus for non-king pieces moving toward their king row.
        if (!piece.isKing) {
          final int progress =
              piece.color == PlayerColor.red ? (7 - row) : row;
          pieceValue += progress * 4;

          // Back-row guard bonus protects against easy opponent promotions.
          if (row == piece.color.homeBackRow) {
            pieceValue += 12;
          }
        }

        // Central squares offer greater tactical reach and mobility.
        if (row >= 2 && row <= 5 && col >= 2 && col <= 5) {
          pieceValue += 10;
        }

        // Side-wall pieces cannot be captured diagonally.
        if (col == 0 || col == CheckersEngine.boardSize - 1) {
          pieceValue += 6;
        }

        if (piece.color == aiColor) {
          score += pieceValue;
          aiPieces++;
        } else {
          score -= pieceValue;
          opponentPieces++;
        }
      }
    }

    if (opponentPieces == 0) return _winScore;
    if (aiPieces == 0) return -_winScore;

    return score;
  }

  /// Orders moves so captures, promotions, and center-bound moves are searched
  /// first, improving Alpha-Beta pruning efficiency.
  List<Move> _orderMoves(Board board, List<Move> moves, PlayerColor player) {
    if (moves.length <= 1) return moves;

    final List<Move> sorted = List<Move>.from(moves);
    sorted.sort((a, b) {
      final int scoreB = _moveOrderPriority(board, b, player);
      final int scoreA = _moveOrderPriority(board, a, player);
      return scoreB.compareTo(scoreA);
    });
    return sorted;
  }

  int _moveOrderPriority(Board board, Move move, PlayerColor player) {
    int priority = 0;
    if (move.isCapture) priority += 50;
    final Piece? moving = board[move.from.row][move.from.col];
    if (moving != null && !moving.isKing && move.to.row == player.kingRow) {
      priority += 30;
    }
    if (move.to.row >= 2 &&
        move.to.row <= 5 &&
        move.to.col >= 2 &&
        move.to.col <= 5) {
      priority += 10;
    }
    return priority;
  }
}
