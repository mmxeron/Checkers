import 'package:material_ui/material_ui.dart';

import '../controllers/game_controller.dart';
import '../logic/checkers_engine.dart';
import '../models/game_mode.dart';
import '../models/move.dart';
import '../models/piece.dart';
import '../models/player_color.dart';
import '../models/position.dart';
import 'piece_widget.dart';

class BoardWidget extends StatelessWidget {
  const BoardWidget({
    super.key,
    required this.controller,
  });

  final GameController controller;

  @override
  Widget build(BuildContext context) {
    final _BoardPalette palette = _BoardPalette.fromTheme(controller.boardTheme);

    final Map<Position, Move> validDestinationMap = {
      for (final Move move in controller.validMovesForSelected) move.to: move,
    };
    final Set<Position> capturableTargets = {
      for (final Move move in controller.validMovesForSelected)
        if (move.capturedPosition != null) move.capturedPosition!,
    };

    final Set<Position> mandatoryOrigins = controller.isMandatoryCaptureActive &&
            !controller.isBotTurn
        ? controller.movablePiecePositions
        : const <Position>{};

    return AspectRatio(
      aspectRatio: 1,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: palette.frameColor,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.35),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
          border: Border.all(
            color: palette.frameAccent.withValues(alpha: 0.45),
            width: 1.5,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(11),
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final double squareSize =
                  constraints.maxWidth / CheckersEngine.boardSize;

              // Collect active pieces for smooth AnimatedPositioned transitions.
              final List<(Piece, Position)> pieces = [];
              for (int row = 0; row < CheckersEngine.boardSize; row++) {
                for (int col = 0; col < CheckersEngine.boardSize; col++) {
                  final Piece? piece = controller.board[row][col];
                  if (piece != null) {
                    pieces.add((piece, Position(row, col)));
                  }
                }
              }

              final CapturedFeedback? capturedFeedback =
                  controller.lastCapturedFeedback;

              return Stack(
                children: [
                  // 1. Base 8x8 alternating light & dark squares.
                  Column(
                    children: List.generate(CheckersEngine.boardSize, (int row) {
                      return Expanded(
                        child: Row(
                          children: List.generate(
                            CheckersEngine.boardSize,
                            (int col) {
                              final Position pos = Position(row, col);
                              final bool isDark = pos.isDarkSquare;
                              final bool isSelected =
                                  controller.selectedPosition == pos;
                              final bool isLastFrom =
                                  controller.lastMove?.from == pos;
                              final bool isLastTo =
                                  controller.lastMove?.to == pos;
                              final bool isHintFrom =
                                  controller.hintMove?.from == pos;
                              final bool isHintTo =
                                  controller.hintMove?.to == pos;
                              final bool isCaptureTarget =
                                  capturableTargets.contains(pos);

                              Color squareColor = isDark
                                  ? palette.darkSquare
                                  : palette.lightSquare;

                              if (isHintFrom || isHintTo) {
                                squareColor = Color.alphaBlend(
                                  const Color(0xFF06B6D4).withValues(alpha: 0.42),
                                  squareColor,
                                );
                              } else if (isSelected) {
                                squareColor = Color.alphaBlend(
                                  const Color(0xFFFACC15).withValues(alpha: 0.32),
                                  squareColor,
                                );
                              } else if (isLastFrom || isLastTo) {
                                squareColor = Color.alphaBlend(
                                  const Color(0xFF38BDF8).withValues(alpha: 0.24),
                                  squareColor,
                                );
                              }

                              return Expanded(
                                child: Container(
                                  color: squareColor,
                                  child: isCaptureTarget
                                      ? Center(
                                          child: Container(
                                            width: squareSize * 0.88,
                                            height: squareSize * 0.88,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: const Color(0xFFFACC15)
                                                    .withValues(alpha: 0.75),
                                                width: 2.2,
                                              ),
                                            ),
                                          ),
                                        )
                                      : null,
                                ),
                              );
                            },
                          ),
                        ),
                      );
                    }),
                  ),

                  // 2. Capture visual burst feedback on the captured square.
                  if (capturedFeedback != null)
                    Positioned(
                      key: ValueKey<String>('cap_${capturedFeedback.id}'),
                      left: capturedFeedback.position.col * squareSize,
                      top: capturedFeedback.position.row * squareSize,
                      width: squareSize,
                      height: squareSize,
                      child: IgnorePointer(
                        child: _CaptureBurstEffect(
                          color: capturedFeedback.color == PlayerColor.red
                              ? const Color(0xFFF87171)
                              : const Color(0xFF94A3B8),
                          size: squareSize,
                        ),
                      ),
                    ),

                  // 3. Animated checker pieces keyed by stable piece ID.
                  for (final (piece, pos) in pieces)
                    AnimatedPositioned(
                      key: ValueKey<String>(piece.id),
                      duration: const Duration(milliseconds: 240),
                      curve: Curves.easeInOutCubic,
                      left: pos.col * squareSize,
                      top: pos.row * squareSize,
                      width: squareSize,
                      height: squareSize,
                      child: IgnorePointer(
                        child: PieceWidget(
                          piece: piece,
                          size: squareSize,
                          isSelected: controller.selectedPosition == pos,
                          isMandatoryMover: mandatoryOrigins.contains(pos),
                        ),
                      ),
                    ),

                  // 4. Legal move destination dot indicators (green = move, yellow = capture).
                  for (final MapEntry<Position, Move> entry
                      in validDestinationMap.entries)
                    Positioned(
                      left: entry.key.col * squareSize,
                      top: entry.key.row * squareSize,
                      width: squareSize,
                      height: squareSize,
                      child: IgnorePointer(
                        child: _MoveIndicatorDot(
                          isCapture: entry.value.isCapture,
                          squareSize: squareSize,
                        ),
                      ),
                    ),

                  // 5. Interactive touch grid overlay.
                  Column(
                    children: List.generate(CheckersEngine.boardSize, (int row) {
                      return Expanded(
                        child: Row(
                          children: List.generate(
                            CheckersEngine.boardSize,
                            (int col) {
                              final Position pos = Position(row, col);
                              return Expanded(
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => controller.onSquareTapped(pos),
                                  child: const SizedBox.expand(),
                                ),
                              );
                            },
                          ),
                        ),
                      );
                    }),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _MoveIndicatorDot extends StatelessWidget {
  const _MoveIndicatorDot({
    required this.isCapture,
    required this.squareSize,
  });

  final bool isCapture;
  final double squareSize;

  @override
  Widget build(BuildContext context) {
    final Color primaryColor =
        isCapture ? const Color(0xFFFACC15) : const Color(0xFF4ADE80);

    return Center(
      child: Container(
        width: squareSize * (isCapture ? 0.46 : 0.36),
        height: squareSize * (isCapture ? 0.46 : 0.36),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: primaryColor.withValues(alpha: 0.90),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.85),
            width: isCapture ? 2.4 : 1.8,
          ),
          boxShadow: [
            BoxShadow(
              color: primaryColor.withValues(alpha: 0.65),
              blurRadius: 10,
              spreadRadius: 1.5,
            ),
          ],
        ),
      ),
    );
  }
}

class _CaptureBurstEffect extends StatelessWidget {
  const _CaptureBurstEffect({
    required this.color,
    required this.size,
  });

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 360),
      curve: Curves.easeOutCubic,
      builder: (BuildContext context, double value, Widget? child) {
        final double opacity = (1.0 - value).clamp(0.0, 1.0);
        final double scale = 0.55 + (value * 0.55);
        return Opacity(
          opacity: opacity,
          child: Transform.scale(
            scale: scale,
            child: Center(
              child: Container(
                width: size * 0.78,
                height: size * 0.78,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: color,
                    width: 3.5 * (1.0 - value * 0.5),
                  ),
                  color: color.withValues(alpha: 0.25 * opacity),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _BoardPalette {
  const _BoardPalette({
    required this.lightSquare,
    required this.darkSquare,
    required this.frameColor,
    required this.frameAccent,
  });

  final Color lightSquare;
  final Color darkSquare;
  final Color frameColor;
  final Color frameAccent;

  factory _BoardPalette.fromTheme(BoardTheme theme) {
    switch (theme) {
      case BoardTheme.warmWood:
        return const _BoardPalette(
          lightSquare: Color(0xFFF3DFC1),
          darkSquare: Color(0xFF8B5A2B),
          frameColor: Color(0xFF4A2C14),
          frameAccent: Color(0xFFD4A373),
        );
      case BoardTheme.slateEmerald:
        return const _BoardPalette(
          lightSquare: Color(0xFFE2E8F0),
          darkSquare: Color(0xFF1F6E5C),
          frameColor: Color(0xFF0F172A),
          frameAccent: Color(0xFF34D399),
        );
    }
  }
}
