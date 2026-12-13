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
import '../models/rule_mode.dart';
import '../services/settings_service.dart';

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

@immutable
class PendingPenalty {
  const PendingPenalty({
    required this.offenderColor,
    required this.piecePosition,
  });

  final PlayerColor offenderColor;
  final Position piecePosition;
}

class _TurnSnapshot {
  const _TurnSnapshot({
    required this.board,
    required this.currentTurn,
    required this.halfMovesWithoutProgress,
    required this.totalMoves,
    required this.lastMove,
  });

  final Board board;
  final PlayerColor currentTurn;
  final int halfMovesWithoutProgress;
  final int totalMoves;
  final Move? lastMove;
}

class GameController extends ChangeNotifier {
  GameController({
    required this._mode,
    this._ruleMode = RuleMode.myanmar,
    this._difficulty = Difficulty.medium,
    this._boardTheme = BoardTheme.warmWood,
    this._hapticsEnabled = true,
    this._missedCapturePenalty = false,
    MinimaxAI? ai,
    SettingsService? settingsService,
    this._botMoveDelay = const Duration(milliseconds: 480),
  })  : _ai = ai ?? MinimaxAI(),
        _settingsService = settingsService ?? SettingsService.instance {
    _initializeGame();
  }

  final MinimaxAI _ai;
  final SettingsService _settingsService;
  final Duration _botMoveDelay;

  static const PlayerColor botColor = PlayerColor.black;

  GameMode _mode;
  RuleMode _ruleMode;
  Difficulty _difficulty;
  BoardTheme _boardTheme;
  bool _hapticsEnabled;
  bool _missedCapturePenalty;

  late Board _board;
  PlayerColor _currentTurn = PlayerColor.red;
  GameStatus _status = GameStatus.playing;
  Position? _selectedPosition;
  Position? _forcedJumpOrigin;
  List<Move> _allLegalMoves = const [];
  List<Move> _validMovesForSelected = const [];
  bool _isBotThinking = false;
  Move? _lastMove;
  Move? _hintMove;
  CapturedFeedback? _lastCapturedFeedback;
  PendingPenalty? _pendingPenalty;
  PendingPenalty? _deferredPenalty;
  String? _penaltyNotice;
  int _captureEventCounter = 0;
  int _halfMovesWithoutProgress = 0;
  int _totalMoves = 0;
  int _sessionToken = 0;
  bool _isDisposed = false;
  bool _resultRecorded = false;
  final List<_TurnSnapshot> _undoStack = [];

  GameMode get mode => _mode;
  RuleMode get ruleMode => _ruleMode;
  Difficulty get difficulty => _difficulty;
  BoardTheme get boardTheme => _boardTheme;
  bool get hapticsEnabled => _hapticsEnabled;
  bool get missedCapturePenalty => _missedCapturePenalty;

  Board get board => _board;
  PlayerColor get currentTurn => _currentTurn;
  GameStatus get status => _status;
  Position? get selectedPosition => _selectedPosition;
  Position? get forcedJumpOrigin => _forcedJumpOrigin;
  List<Move> get allLegalMoves => _allLegalMoves;
  List<Move> get validMovesForSelected => _validMovesForSelected;
  bool get isBotThinking => _isBotThinking;
  Move? get lastMove => _lastMove;
  Move? get hintMove => _hintMove;
  CapturedFeedback? get lastCapturedFeedback => _lastCapturedFeedback;
  PendingPenalty? get pendingPenalty => _pendingPenalty;
  String? get penaltyNotice => _penaltyNotice;
  int get totalMoves => _totalMoves;

  bool get canUndo => _undoStack.isNotEmpty && !_isBotThinking;
  bool get canRequestHint =>
      !_status.isGameOver && !_isBotThinking && !isBotTurn;
  bool get canOfferDraw =>
      _mode == GameMode.twoPlayers && !_status.isGameOver && !_isBotThinking;

  bool get isBotTurn => _mode == GameMode.vsBot && _currentTurn == botColor;

  bool get _isPenaltyHouseRuleActive =>
      _ruleMode == RuleMode.myanmar && _missedCapturePenalty;

  bool get isMandatoryCaptureActive =>
      !_status.isGameOver &&
      !_isPenaltyHouseRuleActive &&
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
    _hintMove = null;
    _lastCapturedFeedback = null;
    _pendingPenalty = null;
    _deferredPenalty = null;
    _penaltyNotice = null;
    _halfMovesWithoutProgress = 0;
    _totalMoves = 0;
    _resultRecorded = false;
    _undoStack.clear();
    _allLegalMoves = _computeLegalMovesForCurrentState();
  }

  /// Test helper allowing unit tests to load a custom board position cleanly.
  @visibleForTesting
  void loadCustomPosition({
    required Board board,
    PlayerColor currentTurn = PlayerColor.red,
  }) {
    _sessionToken++;
    _board = CheckersEngine.cloneBoard(board);
    _currentTurn = currentTurn;
    _status = GameStatus.playing;
    _selectedPosition = null;
    _forcedJumpOrigin = null;
    _validMovesForSelected = const [];
    _isBotThinking = false;
    _lastMove = null;
    _hintMove = null;
    _pendingPenalty = null;
    _deferredPenalty = null;
    _penaltyNotice = null;
    _halfMovesWithoutProgress = 0;
    _totalMoves = 0;
    _resultRecorded = false;
    _undoStack.clear();
    _allLegalMoves = _computeLegalMovesForCurrentState();
    notifyListeners();
  }

  List<Move> _computeLegalMovesForCurrentState() {
    return CheckersEngine.getLegalMoves(
      _board,
      _currentTurn,
      forcedJumpOrigin: _forcedJumpOrigin,
      ruleMode: _ruleMode,
      allowNonCaptureForPenalty:
          _isPenaltyHouseRuleActive && !isBotTurn && _forcedJumpOrigin == null,
    );
  }

  void restartGame() {
    _initializeGame();
    _triggerHaptic(HapticFeedback.lightImpact);
    notifyListeners();
  }

  void startNewGame({
    required GameMode mode,
    RuleMode? ruleMode,
    Difficulty? difficulty,
  }) {
    _mode = mode;
    if (ruleMode != null) _ruleMode = ruleMode;
    if (difficulty != null) _difficulty = difficulty;
    _initializeGame();
    notifyListeners();
  }

  void toggleHaptics() {
    _hapticsEnabled = !_hapticsEnabled;
    _settingsService.setHapticsEnabled(_hapticsEnabled);
    if (_hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    notifyListeners();
  }

  void setBoardTheme(BoardTheme theme) {
    if (_boardTheme == theme) return;
    _boardTheme = theme;
    _settingsService.setBoardTheme(theme);
    _triggerHaptic(HapticFeedback.selectionClick);
    notifyListeners();
  }

  void cycleBoardTheme() {
    final BoardTheme nextTheme = _boardTheme == BoardTheme.warmWood
        ? BoardTheme.slateEmerald
        : BoardTheme.warmWood;
    setBoardTheme(nextTheme);
  }

  void setMissedCapturePenalty(bool enabled) {
    if (_missedCapturePenalty == enabled) return;
    _missedCapturePenalty = enabled;
    _settingsService.setMissedCapturePenalty(enabled);
    _pendingPenalty = null;
    _penaltyNotice = null;
    if (!_status.isGameOver) {
      _allLegalMoves = _computeLegalMovesForCurrentState();
    }
    notifyListeners();
  }

  /// Restores the full board state before the last human turn (including before
  /// an entire multi-jump sequence — single undo per turn).
  void undoLastTurn() {
    if (!canUndo) return;

    _sessionToken++;
    _isBotThinking = false;

    final _TurnSnapshot snapshot = _undoStack.removeLast();
    _board = CheckersEngine.cloneBoard(snapshot.board);
    _currentTurn = snapshot.currentTurn;
    _halfMovesWithoutProgress = snapshot.halfMovesWithoutProgress;
    _totalMoves = snapshot.totalMoves;
    _lastMove = snapshot.lastMove;
    _status = GameStatus.playing;
    _forcedJumpOrigin = null;
    _selectedPosition = null;
    _validMovesForSelected = const [];
    _hintMove = null;
    _pendingPenalty = null;
    _deferredPenalty = null;
    _penaltyNotice = null;
    _resultRecorded = false;
    _allLegalMoves = _computeLegalMovesForCurrentState();

    _triggerHaptic(HapticFeedback.lightImpact);
    notifyListeners();
  }

  /// Computes and highlights a legal hint move respecting mandatory and
  /// maximum-capture rules in the active [RuleMode].
  Move? requestHint() {
    if (!canRequestHint) return null;

    final Move? best = _ai.chooseBestMove(
      board: _board,
      aiColor: _currentTurn,
      difficulty: Difficulty.medium,
      ruleMode: _ruleMode,
      forcedJumpOrigin: _forcedJumpOrigin,
    );

    if (best == null) return null;

    _hintMove = best;
    _selectedPosition = best.from;
    _validMovesForSelected = _allLegalMoves
        .where((Move m) => m.from == best.from)
        .toList(growable: false);

    _triggerHaptic(HapticFeedback.selectionClick);
    notifyListeners();
    return best;
  }

  /// Accepts a mutual draw in 2-player local mode.
  void acceptDraw() {
    if (!canOfferDraw) return;

    _sessionToken++;
    _status = GameStatus.draw;
    _selectedPosition = null;
    _forcedJumpOrigin = null;
    _validMovesForSelected = const [];
    _allLegalMoves = const [];
    _hintMove = null;
    _pendingPenalty = null;
    _recordGameResultIfNeeded();
    _triggerHaptic(HapticFeedback.mediumImpact);
    notifyListeners();
  }

  /// Claims the optional missed-capture penalty in 2-player mode, removing the
  /// offending piece from the board.
  void claimMissedCapturePenalty() {
    final PendingPenalty? penalty = _pendingPenalty;
    if (penalty == null || _status.isGameOver) return;

    final Board nextBoard = CheckersEngine.cloneBoard(_board);
    final Piece? removed =
        nextBoard[penalty.piecePosition.row][penalty.piecePosition.col];
    if (removed != null && removed.color == penalty.offenderColor) {
      nextBoard[penalty.piecePosition.row][penalty.piecePosition.col] = null;
      _board = nextBoard;
      _captureEventCounter++;
      _lastCapturedFeedback = CapturedFeedback(
        id: _captureEventCounter,
        position: penalty.piecePosition,
        color: removed.color,
      );
      _penaltyNotice = '${penalty.offenderColor.label} piece removed (missed capture).';
    }

    _pendingPenalty = null;
    _status = CheckersEngine.evaluateGameStatus(
      _board,
      _currentTurn,
      halfMovesWithoutProgress: _halfMovesWithoutProgress,
      ruleMode: _ruleMode,
    );

    if (_status.isGameOver) {
      _allLegalMoves = const [];
      _recordGameResultIfNeeded();
    } else {
      _allLegalMoves = _computeLegalMovesForCurrentState();
    }

    _triggerHaptic(HapticFeedback.mediumImpact);
    notifyListeners();
  }

  void dismissMissedCapturePenalty() {
    if (_pendingPenalty == null) return;
    _pendingPenalty = null;
    notifyListeners();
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
        _hintMove = null;
        notifyListeners();
        return;
      }

      final List<Move> pieceMoves = _allLegalMoves
          .where((Move move) => move.from == position)
          .toList(growable: false);

      if (pieceMoves.isNotEmpty) {
        _selectedPosition = position;
        _validMovesForSelected = pieceMoves;
        _hintMove = null;
        _triggerHaptic(HapticFeedback.selectionClick);
        notifyListeners();
        return;
      }
    }

    // Tapped empty invalid square or unmovable piece -> clear selection.
    if (_selectedPosition != null || _hintMove != null) {
      _selectedPosition = null;
      _validMovesForSelected = const [];
      _hintMove = null;
      notifyListeners();
    }
  }

  void _executeMove(Move move) {
    // Save one snapshot per human turn (before the first move of a turn,
    // never mid-chain) so a single Undo restores the state before a multi-jump.
    if (!isBotTurn && _forcedJumpOrigin == null) {
      _undoStack.add(
        _TurnSnapshot(
          board: CheckersEngine.cloneBoard(_board),
          currentTurn: _currentTurn,
          halfMovesWithoutProgress: _halfMovesWithoutProgress,
          totalMoves: _totalMoves,
          lastMove: _lastMove,
        ),
      );
    }

    _hintMove = null;
    _penaltyNotice = null;
    _pendingPenalty = null;

    // Optional house rule: detect missed capture before applying move, and
    // preserve it across a multi-jump if the player chose a non-maximal chain.
    if (_isPenaltyHouseRuleActive && !isBotTurn) {
      if (_forcedJumpOrigin == null) {
        _deferredPenalty = null;
        final List<Move> maximalCaptures =
            CheckersEngine.getMyanmarMaximalCaptureFirstSteps(
          _board,
          _currentTurn,
        );
        if (maximalCaptures.isNotEmpty && !maximalCaptures.contains(move)) {
          final bool movedOffender =
              maximalCaptures.any((Move m) => m.from == move.from);
          final Position offendingPos =
              movedOffender ? move.to : maximalCaptures.first.from;
          _deferredPenalty = PendingPenalty(
            offenderColor: _currentTurn,
            piecePosition: offendingPos,
          );
        }
      } else if (_deferredPenalty != null &&
          _deferredPenalty!.piecePosition == move.from) {
        _deferredPenalty = PendingPenalty(
          offenderColor: _deferredPenalty!.offenderColor,
          piecePosition: move.to,
        );
      }
    }

    final Piece? movingPieceBefore = _board[move.from.row][move.from.col];
    final MoveResult result = CheckersEngine.applyMove(
      _board,
      move,
      ruleMode: _ruleMode,
    );

    _board = result.board;
    _lastMove = move;
    _totalMoves++;

    if (move.isCapture ||
        (movingPieceBefore != null && !movingPieceBefore.isKing)) {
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
      // landing square along maximal capture paths until no further jumps exist.
      _forcedJumpOrigin = result.nextForcedJumpOrigin;
      _allLegalMoves = _computeLegalMovesForCurrentState();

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

    // Apply missed-capture penalty immediately in VS Bot, or offer to opponent
    // in 2-player local mode once the turn finishes.
    final PendingPenalty? resolvedPenalty = _deferredPenalty;
    _deferredPenalty = null;
    if (resolvedPenalty != null) {
      if (_mode == GameMode.vsBot) {
        final Piece? offender = _board[resolvedPenalty.piecePosition.row]
            [resolvedPenalty.piecePosition.col];
        if (offender != null &&
            offender.color == resolvedPenalty.offenderColor) {
          _board[resolvedPenalty.piecePosition.row]
              [resolvedPenalty.piecePosition.col] = null;
          _captureEventCounter++;
          _lastCapturedFeedback = CapturedFeedback(
            id: _captureEventCounter,
            position: resolvedPenalty.piecePosition,
            color: offender.color,
          );
          _penaltyNotice = 'Missed capture penalty! Bot removed your piece.';
        }
      } else {
        _pendingPenalty = resolvedPenalty;
      }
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
      ruleMode: _ruleMode,
    );

    if (_status.isGameOver) {
      _allLegalMoves = const [];
      _isBotThinking = false;
      _pendingPenalty = null;
      _recordGameResultIfNeeded();
      _triggerHaptic(HapticFeedback.heavyImpact);
      notifyListeners();
      return;
    }

    _allLegalMoves = _computeLegalMovesForCurrentState();
    notifyListeners();

    if (isBotTurn) {
      _scheduleBotMove();
    }
  }

  void _recordGameResultIfNeeded() {
    if (_resultRecorded || !_status.isGameOver) return;
    _resultRecorded = true;
    _settingsService.recordGameResult(mode: _ruleMode, status: _status);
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
      ruleMode: _ruleMode,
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
        ruleMode: _ruleMode,
      );
      if (_status.isGameOver) {
        _recordGameResultIfNeeded();
      }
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
