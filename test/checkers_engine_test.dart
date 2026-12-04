import 'package:flutter_test/flutter_test.dart';
import 'package:offline_checkers/logic/checkers_engine.dart';
import 'package:offline_checkers/logic/minimax_ai.dart';
import 'package:offline_checkers/models/difficulty.dart';
import 'package:offline_checkers/models/game_mode.dart';
import 'package:offline_checkers/models/move.dart';
import 'package:offline_checkers/models/piece.dart';
import 'package:offline_checkers/models/player_color.dart';
import 'package:offline_checkers/models/position.dart';

Board _emptyBoard() => List.generate(
      CheckersEngine.boardSize,
      (_) => List<Piece?>.filled(CheckersEngine.boardSize, null),
    );

void main() {
  group('CheckersEngine', () {
    test('creates initial 8x8 board with 12 Red and 12 Black on dark squares', () {
      final Board board = CheckersEngine.createInitialBoard();
      expect(CheckersEngine.countPieces(board, PlayerColor.red), 12);
      expect(CheckersEngine.countPieces(board, PlayerColor.black), 12);

      for (int r = 0; r < 8; r++) {
        for (int c = 0; c < 8; c++) {
          final Piece? piece = board[r][c];
          if (piece != null) {
            expect(Position(r, c).isDarkSquare, isTrue);
          }
        }
      }
    });

    test('enforces mandatory capture when jump is available', () {
      final Board board = _emptyBoard();
      board[5][2] = const Piece(id: 'r1', color: PlayerColor.red);
      board[5][6] = const Piece(id: 'r2', color: PlayerColor.red);
      board[4][3] = const Piece(id: 'b1', color: PlayerColor.black);

      final List<Move> legalMoves =
          CheckersEngine.getLegalMoves(board, PlayerColor.red);

      expect(legalMoves.length, 1);
      expect(legalMoves.first.isCapture, isTrue);
      expect(legalMoves.first.from, const Position(5, 2));
      expect(legalMoves.first.to, const Position(3, 4));
      expect(legalMoves.first.capturedPosition, const Position(4, 3));
    });

    test('triggers multi-jump continuation when another capture is available', () {
      final Board board = _emptyBoard();
      board[6][1] = const Piece(id: 'r1', color: PlayerColor.red);
      board[5][2] = const Piece(id: 'b1', color: PlayerColor.black);
      board[3][4] = const Piece(id: 'b2', color: PlayerColor.black);

      const Move firstJump = Move(
        from: Position(6, 1),
        to: Position(4, 3),
        capturedPosition: Position(5, 2),
      );
      final MoveResult firstResult = CheckersEngine.applyMove(board, firstJump);

      expect(firstResult.capturedPiece?.id, 'b1');
      expect(firstResult.mustContinueJump, isTrue);
      expect(firstResult.nextForcedJumpOrigin, const Position(4, 3));

      final List<Move> chainMoves = CheckersEngine.getLegalMoves(
        firstResult.board,
        PlayerColor.red,
        forcedJumpOrigin: firstResult.nextForcedJumpOrigin,
      );
      expect(chainMoves.length, 1);
      expect(chainMoves.first.to, const Position(2, 5));

      final MoveResult secondResult =
          CheckersEngine.applyMove(firstResult.board, chainMoves.first);
      expect(secondResult.capturedPiece?.id, 'b2');
      expect(secondResult.mustContinueJump, isFalse);
      expect(secondResult.nextForcedJumpOrigin, isNull);
    });

    test('promotes regular piece to King on back row and ends turn', () {
      final Board board = _emptyBoard();
      board[2][1] = const Piece(id: 'r1', color: PlayerColor.red);
      board[1][2] = const Piece(id: 'b1', color: PlayerColor.black);
      // Place another black piece behind landing square (0,3) -> (1,4)
      board[1][4] = const Piece(id: 'b2', color: PlayerColor.black);

      const Move crowningJump = Move(
        from: Position(2, 1),
        to: Position(0, 3),
        capturedPosition: Position(1, 2),
      );

      final MoveResult result = CheckersEngine.applyMove(board, crowningJump);
      expect(result.wasPromoted, isTrue);
      expect(result.movedPiece.isKing, isTrue);
      // Standard American/English checkers ends the turn immediately on crowning.
      expect(result.mustContinueJump, isFalse);
    });

    test('allows Kings to move and capture diagonally backward', () {
      final Board board = _emptyBoard();
      board[2][3] =
          const Piece(id: 'rk', color: PlayerColor.red, isKing: true);
      board[3][4] = const Piece(id: 'b1', color: PlayerColor.black);

      final List<Move> captures =
          CheckersEngine.getLegalMoves(board, PlayerColor.red);
      expect(captures.length, 1);
      expect(captures.first.to, const Position(4, 5));
    });

    test('detects win when opponent has no legal moves', () {
      final Board board = _emptyBoard();
      // Black piece trapped at (7,0) cannot move forward (row 7 is bottom).
      // Better: Red piece trapped at (0,1) wouldn't happen since it's a king;
      // trap a Black piece at (6,7) blocked by Red pieces at (7,6).
      board[6][7] = const Piece(id: 'b1', color: PlayerColor.black);
      board[7][6] = const Piece(id: 'r1', color: PlayerColor.red);

      final GameStatus status =
          CheckersEngine.evaluateGameStatus(board, PlayerColor.black);
      expect(status, GameStatus.redWon);
    });
  });

  group('MinimaxAI', () {
    test('selects legal moves across all difficulty levels', () {
      final Board board = CheckersEngine.createInitialBoard();
      final MinimaxAI ai = MinimaxAI();

      for (final Difficulty difficulty in Difficulty.values) {
        final Move? move = ai.chooseBestMove(
          board: board,
          aiColor: PlayerColor.black,
          difficulty: difficulty,
        );
        expect(move, isNotNull);
        final List<Move> legal =
            CheckersEngine.getLegalMoves(board, PlayerColor.black);
        expect(legal, contains(move));
      }
    });

    test('chooses optimal multi-jump chain over single capture on Hard', () {
      final Board board = _emptyBoard();
      board[1][2] = const Piece(id: 'b1', color: PlayerColor.black);
      // Left branch: single capture (1,2) -> (3,0)
      board[2][1] = const Piece(id: 'r1', color: PlayerColor.red);
      // Right branch: double capture (1,2) -> (3,4) -> (5,6)
      board[2][3] = const Piece(id: 'r2', color: PlayerColor.red);
      board[4][5] = const Piece(id: 'r3', color: PlayerColor.red);

      final MinimaxAI ai = MinimaxAI();
      final Move? move = ai.chooseBestMove(
        board: board,
        aiColor: PlayerColor.black,
        difficulty: Difficulty.hard,
      );

      expect(move, isNotNull);
      expect(move!.to, const Position(3, 4));
    });
  });
}
