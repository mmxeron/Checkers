import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../models/difficulty.dart';
import '../models/game_mode.dart';
import '../models/piece.dart';
import '../models/player_color.dart';
import '../widgets/piece_widget.dart';
import 'game_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Difficulty _selectedDifficulty = Difficulty.medium;
  BoardTheme _selectedTheme = BoardTheme.warmWood;
  bool _hapticsEnabled = true;

  void _launchGame(GameMode mode) {
    if (_hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => GameScreen(
          mode: mode,
          difficulty: _selectedDifficulty,
          initialBoardTheme: _selectedTheme,
          initialHapticsEnabled: _hapticsEnabled,
        ),
      ),
    );
  }

  void _showRulesSheet() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (BuildContext context) {
        final ThemeData theme = Theme.of(context);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'American / English Checkers Rules',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 14),
                const _RuleRow(
                  icon: Icons.north_east_rounded,
                  title: 'Standard Movement',
                  description:
                      'Regular pieces move diagonally forward by one dark square. Red moves first.',
                ),
                const SizedBox(height: 10),
                const _RuleRow(
                  icon: Icons.bolt_rounded,
                  title: 'Mandatory Captures',
                  description:
                      'If a jump capture is available, you must take it. Capturable paths glow yellow.',
                ),
                const SizedBox(height: 10),
                const _RuleRow(
                  icon: Icons.repeat_rounded,
                  title: 'Multi-Jumps (Chain Captures)',
                  description:
                      'If another jump is immediately available after landing, continue jumping with the same piece.',
                ),
                const SizedBox(height: 10),
                const _RuleRow(
                  icon: Icons.workspace_premium_rounded,
                  title: 'King Promotion',
                  description:
                      'Reaching the opponent\'s back row crowns a piece as a King, allowing diagonal moves both forward and backward.',
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Header Emblem & Title
                  Column(
                    children: [
                      _HomeEmblem(boardTheme: _selectedTheme),
                      const SizedBox(height: 16),
                      Text(
                        'Checkers',
                        style: theme.textTheme.headlineLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Offline 8×8 Draughts',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),

                  // VS Bot Mode Card
                  Card(
                    elevation: 0,
                    color: colorScheme.surfaceContainerHigh,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide(
                        color: colorScheme.outlineVariant.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: colorScheme.primaryContainer,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  Icons.smart_toy_rounded,
                                  color: colorScheme.onPrimaryContainer,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'VS Bot',
                                      style:
                                          theme.textTheme.titleMedium?.copyWith(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      'Single Player • ${_selectedDifficulty.subtitle}',
                                      style:
                                          theme.textTheme.bodySmall?.copyWith(
                                        color: colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          SegmentedButton<Difficulty>(
                            segments: Difficulty.values
                                .map(
                                  (Difficulty level) =>
                                      ButtonSegment<Difficulty>(
                                    value: level,
                                    label: Text(level.label),
                                  ),
                                )
                                .toList(growable: false),
                            selected: <Difficulty>{_selectedDifficulty},
                            showSelectedIcon: false,
                            onSelectionChanged: (Set<Difficulty> selection) {
                              if (_hapticsEnabled) {
                                HapticFeedback.selectionClick();
                              }
                              setState(() {
                                _selectedDifficulty = selection.first;
                              });
                            },
                          ),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            onPressed: () => _launchGame(GameMode.vsBot),
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: const Text('Play vs Bot'),
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              textStyle: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 2 Players Pass & Play Card
                  Card(
                    elevation: 0,
                    color: colorScheme.surfaceContainerHigh,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide(
                        color: colorScheme.outlineVariant.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: colorScheme.secondaryContainer,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  Icons.people_alt_rounded,
                                  color: colorScheme.onSecondaryContainer,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '2 Players',
                                      style:
                                          theme.textTheme.titleMedium?.copyWith(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      'Pass & Play on this device',
                                      style:
                                          theme.textTheme.bodySmall?.copyWith(
                                        color: colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          FilledButton.tonalIcon(
                            onPressed: () => _launchGame(GameMode.twoPlayers),
                            icon: const Icon(Icons.sports_esports_rounded),
                            label: const Text('Start 2-Player Match'),
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              textStyle: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Preferences: Board Theme, Haptics & Rules
                  Card(
                    elevation: 0,
                    color: colorScheme.surfaceContainer,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.palette_outlined, size: 20),
                              const SizedBox(width: 10),
                              Text(
                                'Board Theme',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const Spacer(),
                              ChoiceChip(
                                label: const Text('Wood'),
                                selected: _selectedTheme == BoardTheme.warmWood,
                                onSelected: (_) {
                                  setState(() {
                                    _selectedTheme = BoardTheme.warmWood;
                                  });
                                },
                              ),
                              const SizedBox(width: 6),
                              ChoiceChip(
                                label: const Text('Emerald'),
                                selected:
                                    _selectedTheme == BoardTheme.slateEmerald,
                                onSelected: (_) {
                                  setState(() {
                                    _selectedTheme = BoardTheme.slateEmerald;
                                  });
                                },
                              ),
                            ],
                          ),
                          const Divider(height: 18),
                          Row(
                            children: [
                              const Icon(Icons.vibration_rounded, size: 20),
                              const SizedBox(width: 10),
                              Text(
                                'Haptic Feedback',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const Spacer(),
                              Switch(
                                value: _hapticsEnabled,
                                onChanged: (bool value) {
                                  if (value) {
                                    HapticFeedback.selectionClick();
                                  }
                                  setState(() {
                                    _hapticsEnabled = value;
                                  });
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  Center(
                    child: TextButton.icon(
                      onPressed: _showRulesSheet,
                      icon: const Icon(Icons.menu_book_rounded, size: 18),
                      label: const Text('How to Play'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeEmblem extends StatelessWidget {
  const _HomeEmblem({required this.boardTheme});

  final BoardTheme boardTheme;

  @override
  Widget build(BuildContext context) {
    final bool isWood = boardTheme == BoardTheme.warmWood;
    final Color light =
        isWood ? const Color(0xFFF3DFC1) : const Color(0xFFE2E8F0);
    final Color dark =
        isWood ? const Color(0xFF8B5A2B) : const Color(0xFF1F6E5C);
    final Color frame =
        isWood ? const Color(0xFF4A2C14) : const Color(0xFF0F172A);

    return Container(
      width: 92,
      height: 92,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: frame,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Column(
          children: [
            Expanded(
              child: Row(
                children: [
                  Expanded(child: Container(color: light)),
                  Expanded(
                    child: Container(
                      color: dark,
                      child: const PieceWidget(
                        piece: Piece(
                          id: 'preview_b',
                          color: PlayerColor.black,
                          isKing: true,
                        ),
                        size: 38,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      color: dark,
                      child: const PieceWidget(
                        piece: Piece(
                          id: 'preview_r',
                          color: PlayerColor.red,
                          isKing: true,
                        ),
                        size: 38,
                      ),
                    ),
                  ),
                  Expanded(child: Container(color: light)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RuleRow extends StatelessWidget {
  const _RuleRow({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: theme.colorScheme.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                description,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
