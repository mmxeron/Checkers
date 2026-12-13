import 'package:material_ui/material_ui.dart';

import '../controllers/game_controller.dart';
import '../models/difficulty.dart';
import '../models/game_mode.dart';
import '../models/player_color.dart';
import '../models/rule_mode.dart';
import '../services/settings_service.dart';
import '../widgets/board_widget.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.mode,
    this.ruleMode = RuleMode.myanmar,
    this.difficulty = Difficulty.medium,
    this.initialBoardTheme = BoardTheme.warmWood,
    this.initialHapticsEnabled = true,
    this.initialMissedCapturePenalty = false,
    this.settingsService,
  });

  final GameMode mode;
  final RuleMode ruleMode;
  final Difficulty difficulty;
  final BoardTheme initialBoardTheme;
  final bool initialHapticsEnabled;
  final bool initialMissedCapturePenalty;
  final SettingsService? settingsService;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late final GameController _controller;
  bool _gameOverDialogShown = false;

  @override
  void initState() {
    super.initState();
    _controller = GameController(
      mode: widget.mode,
      ruleMode: widget.ruleMode,
      difficulty: widget.difficulty,
      boardTheme: widget.initialBoardTheme,
      hapticsEnabled: widget.initialHapticsEnabled,
      missedCapturePenalty: widget.initialMissedCapturePenalty,
      settingsService: widget.settingsService,
    );
    _controller.addListener(_handleControllerUpdate);
  }

  void _handleControllerUpdate() {
    if (_controller.status.isGameOver && !_gameOverDialogShown) {
      _gameOverDialogShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _showGameOverDialog();
        }
      });
    } else if (!_controller.status.isGameOver) {
      _gameOverDialogShown = false;
    }
  }

  Future<void> _confirmRestart() async {
    if (_controller.totalMoves == 0 || _controller.status.isGameOver) {
      _controller.restartGame();
      return;
    }

    final bool? shouldRestart = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Restart Game?'),
          content: const Text(
            'Current board progress will be reset to the starting position.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Restart'),
            ),
          ],
        );
      },
    );

    if (shouldRestart == true && mounted) {
      _controller.restartGame();
    }
  }

  Future<void> _confirmOfferDraw() async {
    if (!_controller.canOfferDraw) return;

    final String offeringPlayer = _controller.currentTurn.label;
    final String opponentPlayer = _controller.currentTurn.opponent.label;

    final bool? accepted = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Draw Offered'),
          content: Text(
            '$offeringPlayer offers a draw. Does $opponentPlayer accept?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Decline'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Accept Draw'),
            ),
          ],
        );
      },
    );

    if (accepted == true && mounted) {
      _controller.acceptDraw();
    }
  }

  Future<void> _showGameOverDialog() async {
    final GameStatus status = _controller.status;
    final bool isVsBot = _controller.mode == GameMode.vsBot;
    final int drawMovesPerSide =
        _controller.ruleMode == RuleMode.myanmar ? 25 : 40;

    final String title;
    final String subtitle;
    final IconData icon;
    final Color accentColor;

    switch (status) {
      case GameStatus.redWon:
        title = isVsBot ? 'You Win!' : 'Red Wins!';
        subtitle = isVsBot
            ? 'Great strategy against the ${_controller.difficulty.label} Bot in ${_controller.ruleMode.displayName}.'
            : 'Red has captured or blocked all Black pieces.';
        icon = Icons.emoji_events_rounded;
        accentColor = const Color(0xFFDC2626);
      case GameStatus.blackWon:
        title = isVsBot ? 'Bot Wins!' : 'Black Wins!';
        subtitle = isVsBot
            ? 'The ${_controller.difficulty.label} Bot outplayed you this round.'
            : 'Black has captured or blocked all Red pieces.';
        icon = isVsBot ? Icons.smart_toy_rounded : Icons.emoji_events_rounded;
        accentColor = const Color(0xFF475569);
      case GameStatus.draw:
        title = 'Draw Game';
        subtitle = isVsBot
            ? '$drawMovesPerSide consecutive king-only moves occurred without a capture or regular piece advance.'
            : 'The game ended in a draw.';
        icon = Icons.handshake_rounded;
        accentColor = const Color(0xFFF59E0B);
      case GameStatus.playing:
        return;
    }

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        final ThemeData theme = Theme.of(dialogContext);
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          contentPadding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 42, color: accentColor),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                subtitle,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _StatPill(
                      label: 'Red Left',
                      value: '${_controller.redPiecesCount}',
                    ),
                    _StatPill(
                      label: 'Black Left',
                      value: '${_controller.blackPiecesCount}',
                    ),
                    _StatPill(
                      label: 'Moves',
                      value: '${_controller.totalMoves}',
                    ),
                  ],
                ),
              ),
            ],
          ),
          actionsAlignment: MainAxisAlignment.spaceBetween,
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                Navigator.of(context).pop();
              },
              child: const Text('Back to Menu'),
            ),
            FilledButton.icon(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                _controller.restartGame();
              },
              icon: const Icon(Icons.replay_rounded),
              label: const Text('Play Again'),
            ),
          ],
        );
      },
    );
  }

  @override
  void dispose() {
    _controller.removeListener(_handleControllerUpdate);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;

    return ListenableBuilder(
      listenable: _controller,
      builder: (BuildContext context, Widget? child) {
        final bool isVsBot = _controller.mode == GameMode.vsBot;
        final String modeTitle =
            isVsBot ? 'VS Bot (${_controller.difficulty.label})' : '2 Players';
        final PendingPenalty? pendingPenalty = _controller.pendingPenalty;

        return Scaffold(
          appBar: AppBar(
            leading: IconButton(
              tooltip: 'Back to Menu',
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: () => Navigator.of(context).pop(),
            ),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  modeTitle,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  _controller.ruleMode.displayName,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            centerTitle: false,
            actions: [
              IconButton(
                tooltip: 'Switch Board Theme',
                icon: Icon(
                  _controller.boardTheme == BoardTheme.warmWood
                      ? Icons.park_outlined
                      : Icons.grid_view_rounded,
                ),
                onPressed: _controller.cycleBoardTheme,
              ),
              IconButton(
                tooltip: _controller.hapticsEnabled
                    ? 'Disable Haptics'
                    : 'Enable Haptics',
                icon: Icon(
                  _controller.hapticsEnabled
                      ? Icons.vibration_rounded
                      : Icons.mobile_off_rounded,
                ),
                onPressed: _controller.toggleHaptics,
              ),
              IconButton(
                tooltip: 'Restart Game',
                icon: const Icon(Icons.refresh_rounded),
                onPressed: _confirmRestart,
              ),
            ],
          ),
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
              child: Column(
                children: [
                  // Turn indicator banner
                  _TurnBanner(controller: _controller),

                  // Optional missed-capture penalty prompt (2-player house rule)
                  if (pendingPenalty != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.errorContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.warning_amber_rounded,
                            size: 18,
                            color: colorScheme.onErrorContainer,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${pendingPenalty.offenderColor.label} missed a capture!',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: colorScheme.onErrorContainer,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: _controller.dismissMissedCapturePenalty,
                            child: const Text('Ignore'),
                          ),
                          FilledButton.tonal(
                            onPressed: _controller.claimMissedCapturePenalty,
                            child: const Text('Remove'),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 8),

                  // Top player strip (Black / Bot)
                  _PlayerStatusBar(
                    name: isVsBot ? 'Bot (Black)' : 'Black',
                    color: PlayerColor.black,
                    remainingPieces: _controller.blackPiecesCount,
                    capturedPieces: _controller.capturedByBlackCount,
                    isActive: !_controller.status.isGameOver &&
                        _controller.currentTurn == PlayerColor.black,
                    isThinking: _controller.isBotThinking,
                  ),
                  const SizedBox(height: 8),

                  // Responsive 8x8 Board
                  Expanded(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 560),
                        child: BoardWidget(controller: _controller),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Bottom player strip (Red / Player 1)
                  _PlayerStatusBar(
                    name: isVsBot ? 'You (Red)' : 'Red',
                    color: PlayerColor.red,
                    remainingPieces: _controller.redPiecesCount,
                    capturedPieces: _controller.capturedByRedCount,
                    isActive: !_controller.status.isGameOver &&
                        _controller.currentTurn == PlayerColor.red,
                    isThinking: false,
                  ),
                  const SizedBox(height: 8),

                  // Action bar: Undo, Hint, Offer Draw (2P)
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      OutlinedButton.icon(
                        onPressed:
                            _controller.canUndo ? _controller.undoLastTurn : null,
                        icon: const Icon(Icons.undo_rounded, size: 18),
                        label: const Text('Undo'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: _controller.canRequestHint
                            ? _controller.requestHint
                            : null,
                        icon: const Icon(Icons.lightbulb_outline_rounded, size: 18),
                        label: const Text('Hint'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                        ),
                      ),
                      if (_controller.mode == GameMode.twoPlayers)
                        OutlinedButton.icon(
                          onPressed:
                              _controller.canOfferDraw ? _confirmOfferDraw : null,
                          icon: const Icon(Icons.handshake_outlined, size: 18),
                          label: const Text('Draw'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),

                  // Subtle contextual hint bar
                  SizedBox(
                    height: 20,
                    child: Center(
                      child: Text(
                        _buildStatusHint(),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: _controller.penaltyNotice != null
                              ? colorScheme.error
                              : _controller.isMandatoryCaptureActive
                                  ? colorScheme.primary
                                  : colorScheme.onSurfaceVariant,
                          fontWeight: _controller.isMandatoryCaptureActive ||
                                  _controller.penaltyNotice != null
                              ? FontWeight.w600
                              : FontWeight.normal,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  String _buildStatusHint() {
    if (_controller.penaltyNotice != null) {
      return _controller.penaltyNotice!;
    }
    if (_controller.status.isGameOver) {
      return 'Game finished — tap Restart to play another round.';
    }
    if (_controller.isBotThinking) {
      return 'Bot is calculating its move...';
    }
    if (_controller.isMultiJumpInProgress) {
      return 'Multi-jump! Continue capturing with the highlighted piece.';
    }
    if (_controller.isMandatoryCaptureActive) {
      return _controller.ruleMode == RuleMode.myanmar
          ? 'Maximum capture required — choose a highlighted jump.'
          : 'Mandatory capture available — choose a highlighted jump.';
    }
    if (_controller.hintMove != null) {
      return 'Suggested move highlighted in blue.';
    }
    if (_controller.selectedPosition != null) {
      return 'Tap a green or yellow dot to move.';
    }
    return 'Tap one of your pieces to view legal moves.';
  }
}

class _TurnBanner extends StatelessWidget {
  const _TurnBanner({required this.controller});

  final GameController controller;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final bool isRedTurn = controller.currentTurn == PlayerColor.red;

    final String label;
    if (controller.status.isGameOver) {
      label = switch (controller.status) {
        GameStatus.redWon => 'Red Wins',
        GameStatus.blackWon => 'Black Wins',
        GameStatus.draw => 'Draw',
        GameStatus.playing => '',
      };
    } else if (controller.isBotThinking) {
      label = 'Bot is thinking...';
    } else {
      label = "${controller.currentTurn.label}'s Turn";
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isRedTurn
                  ? const Color(0xFFDC2626)
                  : const Color(0xFF1E293B),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.75),
                width: 1.5,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          if (controller.isMultiJumpInProgress && !controller.isBotThinking) ...[
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFFFACC15).withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'MULTI-JUMP',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: const Color(0xFFB45309),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ] else if (controller.isMandatoryCaptureActive &&
              !controller.isBotThinking) ...[
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                controller.ruleMode == RuleMode.myanmar
                    ? 'MAX CAPTURE'
                    : 'CAPTURE',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.onPrimaryContainer,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PlayerStatusBar extends StatelessWidget {
  const _PlayerStatusBar({
    required this.name,
    required this.color,
    required this.remainingPieces,
    required this.capturedPieces,
    required this.isActive,
    required this.isThinking,
  });

  final String name;
  final PlayerColor color;
  final int remainingPieces;
  final int capturedPieces;
  final bool isActive;
  final bool isThinking;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final bool isRed = color == PlayerColor.red;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: isActive
            ? colorScheme.primaryContainer.withValues(alpha: 0.45)
            : colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isActive
              ? colorScheme.primary
              : colorScheme.outlineVariant.withValues(alpha: 0.4),
          width: isActive ? 1.8 : 1.0,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isRed ? const Color(0xFFDC2626) : const Color(0xFF1E293B),
              border: Border.all(
                color: isRed
                    ? const Color(0xFFFCA5A5)
                    : const Color(0xFF94A3B8),
                width: 2,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    name,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (isThinking) ...[
                  const SizedBox(width: 8),
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ],
              ],
            ),
          ),
          Text(
            'Pieces: $remainingPieces',
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'Captured: $capturedPieces',
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
