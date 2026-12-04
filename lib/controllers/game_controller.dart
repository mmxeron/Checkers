import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../logic/checkers_engine.dart';
import '../logic/minimax_ai.dart';
import '../models/difficulty.dart';
import '../models/game_mode.dart';
import '../models/move.dart';
import '../models/piece.dart';
import '../models/player_color.dart';
import '../models/position.dart';

@immutable
class CapturedFeedback {
  const CapturedFeedback({
    required this.id,
    required this.position,
    required this.color,
  });

  final int id;
  final Position position;
  final PlayerColor color;
}

class GameController extends ChangeNotifier {
  GameController({
    required this._mode,
    this._difficulty = Difficulty.medium,
    this._boardTheme = BoardTheme.warmWood,
    this._hapticsEnabled = true,
    MinimaxAI? ai,
    this._botMoveDelay = const Duration(milliseconds: 480),
  }) : _ai = ai ?? MinimaxAI() {
    _initializeGame();
  }

  final MinimaxAI _ai;
  final Duration _botMoveDelay;

  static const PlayerColor botColor = PlayerColor.black;

  GameMode _mode;
  Difficulty _difficulty;
  BoardTheme _boardTheme;
  bool _hapticsEnabled;

  late Board _board;
  PlayerColor _currentTurn = PlayerColor.red;
  GameStatus _status = GameStatus.playing;
  Position? _selectedPosition;
  Position? _forcedJumpOrigin;
  List<Move> _allLegalMoves = const [];
  List<Move> _validMovesForSelected = const [];
  bool _isBotThinking = false;
  Move? _lastMove;
  CapturedFeedback? _lastCapturedFeedback;
  int _captureEventCounter = 0;
  int _halfMovesWithoutProgress = 0;
  int _totalMoves = 0;
  int _sessionToken = 0;
  bool _isDisposed = false;

  GameMode get mode => _mode;
  Difficulty get difficulty => _difficulty;
  BoardTheme get boardTheme => _boardTheme;
  bool get hapticsEnabled => _hapticsEnabled;

  Board get board => _board;
  PlayerColor get currentTurn => _currentTurn;
  GameStatus get status => _status;
  Position? get selectedPosition => _selectedPosition;
  Position? get forcedJumpOrigin => _forcedJumpOrigin;
  List<Move> get allLegalMoves => _allLegalMoves;
  List<Move> get validMovesForSelected => _validMovesForSelected;
  bool get isBotThinking => _isBotThinking;
  Move? get lastMove => _lastMove;
  CapturedFeedback? get lastCapturedFeedback => _lastCapturedFeedback;
  int get totalMoves => _totalMoves;

  bool get isBotTurn => _mode == GameMode.vsBot && _currentTurn == botColor;

  bool get isMandatoryCaptureActive =>
      !_status.isGameOver &&
      _allLegalMoves.isNotEmpty &&
      _allLegalMoves.first.isCapture;

  bool get isMultiJumpInProgress => _forcedJumpOrigin != null;

  Set<Position> get movablePiecePositions =>
      {for (final Move move in _allLegalMoves) move.from};

  int get redPiecesCount => CheckersEngine.countPieces(_board, PlayerColor.red);
  int get blackPiecesCount =>
      CheckersEngine.countPieces(_board, PlayerColor.black);

  /// Pieces captured BY Red (i.e. Black pieces removed from the board).
  int get capturedByRedCount => 12 - blackPiecesCount;

  /// Pieces captured BY Black (i.e. Red pieces removed from the board).
  int get capturedByBlackCount => 12 - redPiecesCount;

  void _initializeGame() {
    _sessionToken++;
    _board = CheckersEngine.createInitialBoard();
    _currentTurn = PlayerColor.red;
    _status = GameStatus.playing;
    _selectedPosition = null;
    _forcedJumpOrigin = null;
    _validMovesForSelected = const [];
    _isBotThinking = false;
    _lastMove = null;
    _lastCapturedFeedback = null;
    _halfMovesWithoutProgress = 0;
    _totalMoves = 0;
    _allLegalMoves = CheckersEngine.getLegalMoves(_board, _currentTurn);
  }

  void restartGame() {
    _initializeGame();
    _triggerHaptic(HapticFeedback.lightImpact);
    notifyListeners();
  }

  void startNewGame({
    required GameMode mode,
    Difficulty? difficulty,
  }) {
    _mode = mode;
    if (difficulty != null) {
      _difficulty = difficulty;
    }
    _initializeGame();
    notifyListeners();
  }

  void toggleHaptics() {
    _hapticsEnabled = !_hapticsEnabled;
    if (_hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    notifyListeners();
  }

  void setBoardTheme(BoardTheme theme) {
    if (_boardTheme == theme) return;
    _boardTheme = theme;
    _triggerHaptic(HapticFeedback.selectionClick);
    notifyListeners();
  }

  void cycleBoardTheme() {
    final BoardTheme nextTheme = _boardTheme == BoardTheme.warmWood
        ? BoardTheme.slateEmerald
        : BoardTheme.warmWood;
    setBoardTheme(nextTheme);
  }

  void onSquareTapped(Position position) {
    if (_status.isGameOver || _isBotThinking || isBotTurn) {
      return;
    }

    // 1. Check if the tapped square is a valid destination for the selected piece.
    for (final Move move in _validMovesForSelected) {
      if (move.to == position) {
        _executeMove(move);
        return;
      }
    }

    // 2. If a multi-jump chain is active, keep the jumping piece locked in.
    if (_forcedJumpOrigin != null) {
      _selectedPosition = _forcedJumpOrigin;
      _validMovesForSelected = _allLegalMoves;
      _triggerHaptic(HapticFeedback.selectionClick);
      notifyListeners();
      return;
    }

    // 3. Otherwise, handle piece selection/deselection.
    final Piece? tappedPiece = _board[position.row][position.col];
    if (tappedPiece != null && tappedPiece.color == _currentTurn) {
      if (_selectedPosition == position) {
        _selectedPosition = null;
        _validMovesForSelected = const [];
        notifyListeners();
        return;
      }

      final List<Move> pieceMoves = _allLegalMoves
          .where((Move move) => move.from == position)
          .toList(growable: false);

      if (pieceMoves.isNotEmpty) {
        _selectedPosition = position;
        _validMovesForSelected = pieceMoves;
        _triggerHaptic(HapticFeedback.selectionClick);
        notifyListeners();
        return;
      }
    }

    // Tapped empty invalid square or unmovable piece -> clear selection.
    if (_selectedPosition != null) {
      _selectedPosition = null;
      _validMovesForSelected = const [];
      notifyListeners();
    }
  }

  void _executeMove(Move move) {
    final Piece? movingPieceBefore = _board[move.from.row][move.from.col];
    final MoveResult result = CheckersEngine.applyMove(_board, move);

    _board = result.board;
    _lastMove = move;
    _totalMoves++;

    if (move.isCapture || (movingPieceBefore != null && !movingPieceBefore.isKing)) {
      _halfMovesWithoutProgress = 0;
    } else {
      _halfMovesWithoutProgress++;
    }

    if (result.capturedPiece != null && move.capturedPosition != null) {
      _captureEventCounter++;
      _lastCapturedFeedback = CapturedFeedback(
        id: _captureEventCounter,
        position: move.capturedPosition!,
        color: result.capturedPiece!.color,
      );
      _triggerHaptic(HapticFeedback.mediumImpact);
    } else if (result.wasPromoted) {
      _triggerHaptic(HapticFeedback.heavyImpact);
    } else {
      _triggerHaptic(HapticFeedback.lightImpact);
    }

    if (result.mustContinueJump) {
      // Multi-jump state transition:
      // The same player keeps their turn and must continue jumping from the
      // landing square until no further captures are available.
      _forcedJumpOrigin = result.nextForcedJumpOrigin;
      _allLegalMoves = CheckersEngine.getLegalMoves(
        _board,
        _currentTurn,
        forcedJumpOrigin: _forcedJumpOrigin,
      );

      if (isBotTurn) {
        _selectedPosition = null;
        _validMovesForSelected = const [];
        notifyListeners();
        _scheduleBotMove();
      } else {
        _selectedPosition = _forcedJumpOrigin;
        _validMovesForSelected = _allLegalMoves;
        notifyListeners();
      }
      return;
    }

    // Turn ends: clear selection/chain state and pass to the opponent.
    _forcedJumpOrigin = null;
    _selectedPosition = null;
    _validMovesForSelected = const [];
    _currentTurn = _currentTurn.opponent;

    _status = CheckersEngine.evaluateGameStatus(
      _board,
      _currentTurn,
      halfMovesWithoutProgress: _halfMovesWithoutProgress,
    );

    if (_status.isGameOver) {
      _allLegalMoves = const [];
      _isBotThinking = false;
      _triggerHaptic(HapticFeedback.heavyImpact);
      notifyListeners();
      return;
    }

    _allLegalMoves = CheckersEngine.getLegalMoves(_board, _currentTurn);
    notifyListeners();

    if (isBotTurn) {
      _scheduleBotMove();
    }
  }

  Future<void> _scheduleBotMove() async {
    final int token = _sessionToken;
    _isBotThinking = true;
    notifyListeners();

    await Future<void>.delayed(_botMoveDelay);

    if (_isDisposed || token != _sessionToken || _status.isGameOver) {
      return;
    }

    final Move? bestMove = _ai.chooseBestMove(
      board: _board,
      aiColor: botColor,
      difficulty: _difficulty,
      forcedJumpOrigin: _forcedJumpOrigin,
    );

    if (_isDisposed || token != _sessionToken) {
      return;
    }

    _isBotThinking = false;

    if (bestMove == null) {
      _status = CheckersEngine.evaluateGameStatus(
        _board,
        _currentTurn,
        halfMovesWithoutProgress: _halfMovesWithoutProgress,
      );
      notifyListeners();
      return;
    }

    _executeMove(bestMove);
  }

  void _triggerHaptic(Future<void> Function() action) {
    if (_hapticsEnabled) {
      action();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _sessionToken++;
    super.dispose();
  }
}
