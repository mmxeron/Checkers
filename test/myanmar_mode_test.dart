import 'package:flutter_test/flutter_test.dart';
import 'package:offline_checkers/controllers/game_controller.dart';
import 'package:offline_checkers/logic/checkers_engine.dart';
import 'package:offline_checkers/logic/minimax_ai.dart';
import 'package:offline_checkers/models/difficulty.dart';
import 'package:offline_checkers/models/game_mode.dart';
import 'package:offline_checkers/models/move.dart';
import 'package:offline_checkers/models/piece.dart';
import 'package:offline_checkers/models/player_color.dart';
import 'package:offline_checkers/models/position.dart';
import 'package:offline_checkers/models/rule_mode.dart';
import 'package:offline_checkers/services/settings_service.dart';

Board _emptyBoard() => List.generate(
      CheckersEngine.boardSize,
      (_) => List<Piece?>.filled(CheckersEngine.boardSize, null),
    );

void main() {
  group('Myanmar Mode Rules (Spec Section 5 Test Cases)', () {
    test('1. Normal piece with a capture available: only capture moves are offered',
        () {
      final Board board = _emptyBoard();
      board[5][2] = const Piece(id: 'r1', color: PlayerColor.red);
      board[5][6] = const Piece(id: 'r2', color: PlayerColor.red);
      board[4][3] = const Piece(id: 'b1', color: PlayerColor.black);

      final List<Move> legal = CheckersEngine.getLegalMoves(
        board,
        PlayerColor.red,
        ruleMode: RuleMode.myanmar,
      );

      expect(legal, hasLength(1));
      expect(legal.first.isCapture, isTrue);
      expect(legal.first.from, const Position(5, 2));
      expect(legal.first.to, const Position(3, 4));
    });

    test('2. Two capture options capturing 1 vs 3 pieces: only the 3-piece sequence is legal',
        () {
      final Board board = _emptyBoard();
      // Piece r1 can capture 1 piece: (5,0) -> (3,2) over (4,1)
      board[5][0] = const Piece(id: 'r1', color: PlayerColor.red);
      board[4][1] = const Piece(id: 'b_single', color: PlayerColor.black);

      // Piece r2 can capture 3 pieces in a forward chain:
      // (7,2) -> (5,4) -> (3,2) -> (1,4)
      board[7][2] = const Piece(id: 'r2', color: PlayerColor.red);
      board[6][3] = const Piece(id: 'b1', color: PlayerColor.black);
      board[4][3] = const Piece(id: 'b2', color: PlayerColor.black);
      board[2][3] = const Piece(id: 'b3', color: PlayerColor.black);

      final List<Move> legal = CheckersEngine.getLegalMoves(
        board,
        PlayerColor.red,
        ruleMode: RuleMode.myanmar,
      );

      // The 1-piece capture from (5,0) MUST be illegal; only (7,2)->(5,4) is offered.
      expect(legal, hasLength(1));
      expect(legal.first.from, const Position(7, 2));
      expect(legal.first.to, const Position(5, 4));

      final List<List<Move>> sequences =
          CheckersEngine.getMyanmarMaximalCaptureSequences(
        board,
        PlayerColor.red,
      );
      expect(sequences, hasLength(1));
      expect(sequences.first, hasLength(3));
    });

    test('3. Normal piece cannot capture backwards', () {
      final Board board = _emptyBoard();
      board[3][4] = const Piece(id: 'r1', color: PlayerColor.red);
      // Enemy behind Red (row 4 is backward for Red since Red moves up -1)
      board[4][3] = const Piece(id: 'b1', color: PlayerColor.black);
      board[4][5] = const Piece(id: 'b2', color: PlayerColor.black);

      final List<Move> legal = CheckersEngine.getLegalMoves(
        board,
        PlayerColor.red,
        ruleMode: RuleMode.myanmar,
      );

      expect(legal.every((Move m) => !m.isCapture), isTrue);
      expect(
        legal.map((Move m) => m.to).toSet(),
        equals({const Position(2, 3), const Position(2, 5)}),
      );
    });

    test('4. King slides 5 squares diagonally without capturing', () {
      final Board board = _emptyBoard();
      board[6][1] = const Piece(id: 'rk', color: PlayerColor.red, isKing: true);

      final List<Move> legal = CheckersEngine.getLegalMoves(
        board,
        PlayerColor.red,
        ruleMode: RuleMode.myanmar,
      );

      // Up-right diagonal from (6,1) includes (5,2), (4,3), (3,4), (2,5), (1,6), (0,7)
      // (1,6) is 5 squares away diagonally!
      expect(
        legal,
        contains(const Move(from: Position(6, 1), to: Position(1, 6))),
      );
      expect(
        legal,
        contains(const Move(from: Position(6, 1), to: Position(0, 7))),
      );
    });

    test('5. King captures an enemy 3 squares away and can choose among multiple landing squares',
        () {
      final Board board = _emptyBoard();
      board[7][0] = const Piece(id: 'rk', color: PlayerColor.red, isKing: true);
      // Enemy 3 squares away diagonally at (4,3)
      board[4][3] = const Piece(id: 'b1', color: PlayerColor.black);

      final List<Move> legal = CheckersEngine.getLegalMoves(
        board,
        PlayerColor.red,
        ruleMode: RuleMode.myanmar,
      );

      // Landing squares beyond (4,3) along (-1,+1): (3,4), (2,5), (1,6), (0,7)
      expect(legal.every((Move m) => m.isCapture), isTrue);
      expect(
        legal.map((Move m) => m.to).toSet(),
        equals({
          const Position(3, 4),
          const Position(2, 5),
          const Position(1, 6),
          const Position(0, 7),
        }),
      );
      expect(
        legal.every((Move m) => m.capturedPosition == const Position(4, 3)),
        isTrue,
      );
    });

    test('6. King multi-jump changing direction, capturing 2+ pieces in one turn, maximum enforced',
        () {
      final Board board = _emptyBoard();
      board[6][1] = const Piece(id: 'rk', color: PlayerColor.red, isKing: true);
      // First enemy along up-right diagonal at (4,3)
      board[4][3] = const Piece(id: 'b1', color: PlayerColor.black);
      // Second enemy reachable ONLY if King lands on (2,5) and changes direction
      // to down-right (+1,+1) jumping over (3,6) onto (4,7)
      board[3][6] = const Piece(id: 'b2', color: PlayerColor.black);

      // Landing on (3,4) or (1,6) or (0,7) only captures 1 piece.
      // Landing on (2,5) allows capturing (3,6) -> (4,7) for 2 pieces total!
      final List<Move> legalFirstSteps = CheckersEngine.getLegalMoves(
        board,
        PlayerColor.red,
        ruleMode: RuleMode.myanmar,
      );

      expect(legalFirstSteps, hasLength(1));
      expect(legalFirstSteps.first.to, const Position(2, 5));

      final MoveResult step1 = CheckersEngine.applyMove(
        board,
        legalFirstSteps.first,
        ruleMode: RuleMode.myanmar,
      );
      expect(step1.mustContinueJump, isTrue);
      expect(step1.nextForcedJumpOrigin, const Position(2, 5));

      final List<Move> legalSecondSteps = CheckersEngine.getLegalMoves(
        step1.board,
        PlayerColor.red,
        forcedJumpOrigin: step1.nextForcedJumpOrigin,
        ruleMode: RuleMode.myanmar,
      );
      expect(legalSecondSteps, hasLength(1));
      expect(legalSecondSteps.first.to, const Position(4, 7));
      expect(legalSecondSteps.first.capturedPosition, const Position(3, 6));
    });

    test('7. Piece jumps through last row during multi-capture and ends elsewhere: not crowned',
        () {
      final Board board = _emptyBoard();
      board[2][1] = const Piece(id: 'r1', color: PlayerColor.red);
      board[1][2] = const Piece(id: 'b1', color: PlayerColor.black);
      board[1][4] = const Piece(id: 'b2', color: PlayerColor.black);

      // Sequence passes through row 0 at (0,3) and ends at (2,5): must NOT crown!
      final MoveResult result = CheckersEngine.applySequence(
        board,
        const [
          Move(
            from: Position(2, 1),
            to: Position(0, 3),
            capturedPosition: Position(1, 2),
          ),
          Move(
            from: Position(0, 3),
            to: Position(2, 5),
            capturedPosition: Position(1, 4),
          ),
        ],
        ruleMode: RuleMode.myanmar,
      );

      expect(result.wasPromoted, isFalse);
      expect(result.movedPiece.isKing, isFalse);
      expect(result.board[2][5]?.isKing, isFalse);
    });

    test('8. Piece ends move on last row: crowned, turn ends', () {
      final Board board = _emptyBoard();
      board[2][1] = const Piece(id: 'r1', color: PlayerColor.red);
      board[1][2] = const Piece(id: 'b1', color: PlayerColor.black);
      // Even with an enemy behind (0,3) at (1,4), a normal Red piece cannot
      // capture backwards, so its move ends on row 0 and it is crowned King.
      board[1][4] = const Piece(id: 'b2', color: PlayerColor.black);

      const Move move = Move(
        from: Position(2, 1),
        to: Position(0, 3),
        capturedPosition: Position(1, 2),
      );
      final MoveResult result = CheckersEngine.applyMove(
        board,
        move,
        ruleMode: RuleMode.myanmar,
      );

      expect(result.wasPromoted, isTrue);
      expect(result.movedPiece.isKing, isTrue);
      expect(result.mustContinueJump, isFalse);
      expect(result.nextForcedJumpOrigin, isNull);
    });

    test('9. Blocked player with pieces remaining loses', () {
      final Board board = _emptyBoard();
      board[6][7] = const Piece(id: 'b1', color: PlayerColor.black);
      board[7][6] = const Piece(id: 'r1', color: PlayerColor.red);

      final GameStatus status = CheckersEngine.evaluateGameStatus(
        board,
        PlayerColor.black,
        ruleMode: RuleMode.myanmar,
      );
      expect(status, GameStatus.redWon);
    });

    test('10. Mode switch does not corrupt saved settings/statistics; stats tracked per mode',
        () async {
      final InMemoryKeyValueStore store = InMemoryKeyValueStore();
      final SettingsService service = SettingsService(store: store);

      // Default on first launch must be Myanmar mode.
      final AppSettings initial = await service.load();
      expect(initial.ruleMode, RuleMode.myanmar);
      expect(initial.missedCapturePenalty, isFalse);

      await service.recordGameResult(
        mode: RuleMode.myanmar,
        status: GameStatus.redWon,
      );
      await service.setRuleMode(RuleMode.international);
      await service.recordGameResult(
        mode: RuleMode.international,
        status: GameStatus.blackWon,
      );
      await service.setBoardTheme(BoardTheme.slateEmerald);

      // Reload from persistent store into a fresh SettingsService instance.
      final SettingsService reloadedService = SettingsService(store: store);
      final AppSettings reloaded = await reloadedService.load();

      expect(reloaded.ruleMode, RuleMode.international);
      expect(reloaded.boardTheme, BoardTheme.slateEmerald);
      expect(reloaded.statsFor(RuleMode.myanmar).wins, 1);
      expect(reloaded.statsFor(RuleMode.myanmar).losses, 0);
      expect(reloaded.statsFor(RuleMode.international).wins, 0);
      expect(reloaded.statsFor(RuleMode.international).losses, 1);
    });
  });

  group('Myanmar Mode AI, Undo, Hints & House Rules', () {
    test('AI evaluates flying kings higher in Myanmar mode and chooses legal moves',
        () {
      final Board board = _emptyBoard();
      board[4][3] = const Piece(id: 'bk', color: PlayerColor.black, isKing: true);
      board[5][6] = const Piece(id: 'r1', color: PlayerColor.red);

      final MinimaxAI ai = MinimaxAI();
      final int myanmarScore = ai.evaluateBoard(
        board,
        PlayerColor.black,
        ruleMode: RuleMode.myanmar,
      );
      final int intlScore = ai.evaluateBoard(
        board,
        PlayerColor.black,
        ruleMode: RuleMode.international,
      );

      expect(myanmarScore, greaterThan(intlScore));

      for (final Difficulty diff in Difficulty.values) {
        final Move? move = ai.chooseBestMove(
          board: CheckersEngine.createInitialBoard(),
          aiColor: PlayerColor.black,
          difficulty: diff,
          ruleMode: RuleMode.myanmar,
        );
        expect(move, isNotNull);
      }
    });

    test('Undo restores full board state before a multi-jump sequence (single undo per turn)',
        () {
      final GameController controller = GameController(
        mode: GameMode.twoPlayers,
        ruleMode: RuleMode.myanmar,
        hapticsEnabled: false,
      );

      final Board board = _emptyBoard();
      board[6][1] = const Piece(id: 'r1', color: PlayerColor.red);
      board[5][2] = const Piece(id: 'b1', color: PlayerColor.black);
      board[3][4] = const Piece(id: 'b2', color: PlayerColor.black);
      board[0][7] = const Piece(id: 'b3', color: PlayerColor.black);
      controller.loadCustomPosition(board: board, currentTurn: PlayerColor.red);

      // Perform first jump (6,1) -> (4,3)
      controller.onSquareTapped(const Position(6, 1));
      controller.onSquareTapped(const Position(4, 3));
      expect(controller.isMultiJumpInProgress, isTrue);
      expect(controller.blackPiecesCount, 2);

      // Perform second jump (4,3) -> (2,5)
      controller.onSquareTapped(const Position(2, 5));
      expect(controller.isMultiJumpInProgress, isFalse);
      expect(controller.blackPiecesCount, 1);
      expect(controller.currentTurn, PlayerColor.black);

      // Single undo must restore BEFORE both jumps!
      controller.undoLastTurn();
      expect(controller.currentTurn, PlayerColor.red);
      expect(controller.blackPiecesCount, 3);
      expect(controller.board[6][1]?.id, 'r1');
      expect(controller.board[5][2]?.id, 'b1');
      expect(controller.board[3][4]?.id, 'b2');
      controller.dispose();
    });

    test('Hint respects maximum capture rule in Myanmar mode', () {
      final GameController controller = GameController(
        mode: GameMode.twoPlayers,
        ruleMode: RuleMode.myanmar,
        hapticsEnabled: false,
      );

      final Board board = _emptyBoard();
      board[5][0] = const Piece(id: 'r1', color: PlayerColor.red);
      board[4][1] = const Piece(id: 'b_one', color: PlayerColor.black);
      board[7][2] = const Piece(id: 'r2', color: PlayerColor.red);
      board[6][3] = const Piece(id: 'b1', color: PlayerColor.black);
      board[4][3] = const Piece(id: 'b2', color: PlayerColor.black);
      controller.loadCustomPosition(board: board, currentTurn: PlayerColor.red);

      final Move? hint = controller.requestHint();
      expect(hint, isNotNull);
      // Must suggest the 2-piece capture starting from (7,2), NOT the 1-piece capture from (5,0).
      expect(hint!.from, const Position(7, 2));
      expect(hint.to, const Position(5, 4));
      controller.dispose();
    });

    test('Hard AI stays fast in multi-flying-king Myanmar endgame', () {
      final Board board = _emptyBoard();
      board[1][2] = const Piece(id: 'bk1', color: PlayerColor.black, isKing: true);
      board[2][5] = const Piece(id: 'bk2', color: PlayerColor.black, isKing: true);
      board[6][1] = const Piece(id: 'rk1', color: PlayerColor.red, isKing: true);
      board[5][6] = const Piece(id: 'rk2', color: PlayerColor.red, isKing: true);

      final Stopwatch sw = Stopwatch()..start();
      final Move? move = MinimaxAI().chooseBestMove(
        board: board,
        aiColor: PlayerColor.black,
        difficulty: Difficulty.hard,
        ruleMode: RuleMode.myanmar,
      );
      sw.stop();

      expect(move, isNotNull);
      expect(sw.elapsedMilliseconds, lessThan(2000));
    });

    test('Missed capture penalty is preserved when player chooses non-maximal multi-jump',
        () {
      final GameController controller = GameController(
        mode: GameMode.twoPlayers,
        ruleMode: RuleMode.myanmar,
        hapticsEnabled: false,
        missedCapturePenalty: true,
      );

      final Board board = _emptyBoard();
      // Piece r1 has a 2-piece multi-jump on the left: (6,1)->(4,3)->(2,1)
      board[6][1] = const Piece(id: 'r1', color: PlayerColor.red);
      board[5][2] = const Piece(id: 'b1', color: PlayerColor.black);
      board[3][2] = const Piece(id: 'b2', color: PlayerColor.black);

      // Piece r2 has a 3-piece multi-jump on the right: (7,4)->(5,6)->(3,4)->(1,6)
      board[7][4] = const Piece(id: 'r2', color: PlayerColor.red);
      board[6][5] = const Piece(id: 'b3', color: PlayerColor.black);
      board[4][5] = const Piece(id: 'b4', color: PlayerColor.black);
      board[2][5] = const Piece(id: 'b5', color: PlayerColor.black);

      // Keep one extra black piece so game doesn't end immediately
      board[0][1] = const Piece(id: 'b6', color: PlayerColor.black);

      controller.loadCustomPosition(board: board, currentTurn: PlayerColor.red);

      // Red chooses the shorter 2-piece chain with r1 instead of r2's 3-piece chain.
      controller.onSquareTapped(const Position(6, 1));
      controller.onSquareTapped(const Position(4, 3));
      expect(controller.isMultiJumpInProgress, isTrue);

      // Finish the 2-piece chain: (4,3)->(2,1)
      controller.onSquareTapped(const Position(2, 1));
      expect(controller.isMultiJumpInProgress, isFalse);

      // Penalty must be preserved and offered to Black to remove r2 at (7,4)!
      expect(controller.pendingPenalty, isNotNull);
      expect(controller.pendingPenalty!.piecePosition, const Position(7, 4));

      controller.claimMissedCapturePenalty();
      expect(controller.board[7][4], isNull);
      expect(controller.pendingPenalty, isNull);
      controller.dispose();
    });

    test('Myanmar mode declares draw after 25 consecutive king-only moves per side (50 plies)',
        () {
      final Board board = _emptyBoard();
      board[2][1] = const Piece(id: 'rk', color: PlayerColor.red, isKing: true);
      board[5][6] = const Piece(id: 'bk', color: PlayerColor.black, isKing: true);

      expect(
        CheckersEngine.evaluateGameStatus(
          board,
          PlayerColor.red,
          halfMovesWithoutProgress: 49,
          ruleMode: RuleMode.myanmar,
        ),
        GameStatus.playing,
      );
      expect(
        CheckersEngine.evaluateGameStatus(
          board,
          PlayerColor.red,
          halfMovesWithoutProgress: 50,
          ruleMode: RuleMode.myanmar,
        ),
        GameStatus.draw,
      );
    });
  });
}
