import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/difficulty.dart';
import '../models/game_mode.dart';
import '../models/piece.dart';
import '../models/player_color.dart';
import '../models/rule_mode.dart';
import '../services/settings_service.dart';
import '../widgets/piece_widget.dart';
import 'game_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.settingsService,
  });

  final SettingsService? settingsService;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final SettingsService _settingsService;
  AppSettings _settings = const AppSettings();
  Difficulty _selectedDifficulty = Difficulty.medium;
  bool _userModifiedSettings = false;

  @override
  void initState() {
    super.initState();
    _settingsService = widget.settingsService ?? SettingsService.instance;
    _settings = _settingsService.current;
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final AppSettings loaded = await _settingsService.load();
    if (!mounted || _userModifiedSettings) return;
    setState(() {
      _settings = loaded;
    });
  }

  Future<void> _selectRuleMode(RuleMode mode) async {
    _userModifiedSettings = true;
    if (_settings.hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    setState(() {
      _settings = _settings.copyWith(ruleMode: mode);
    });
    await _settingsService.setRuleMode(mode);
  }

  Future<void> _selectBoardTheme(BoardTheme theme) async {
    _userModifiedSettings = true;
    setState(() {
      _settings = _settings.copyWith(boardTheme: theme);
    });
    await _settingsService.setBoardTheme(theme);
  }

  Future<void> _toggleHaptics(bool value) async {
    _userModifiedSettings = true;
    if (value) {
      HapticFeedback.selectionClick();
    }
    setState(() {
      _settings = _settings.copyWith(hapticsEnabled: value);
    });
    await _settingsService.setHapticsEnabled(value);
  }

  Future<void> _toggleMissedCapturePenalty(bool value) async {
    _userModifiedSettings = true;
    if (_settings.hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    setState(() {
      _settings = _settings.copyWith(missedCapturePenalty: value);
    });
    await _settingsService.setMissedCapturePenalty(value);
  }

  Future<void> _launchGame(GameMode mode) async {
    if (_settings.hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => GameScreen(
          mode: mode,
          ruleMode: _settings.ruleMode,
          difficulty: _selectedDifficulty,
          initialBoardTheme: _settings.boardTheme,
          initialHapticsEnabled: _settings.hapticsEnabled,
          initialMissedCapturePenalty: _settings.missedCapturePenalty,
          settingsService: _settingsService,
        ),
      ),
    );
    // Refresh saved theme/haptics/stats after returning from GameScreen.
    if (mounted) {
      setState(() {
        _settings = _settingsService.current;
      });
    }
  }

  void _showRulesSheet() {
    RuleMode viewingMode = _settings.ruleMode;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheetState) {
            final ThemeData theme = Theme.of(context);
            final bool isMyanmar = viewingMode == RuleMode.myanmar;

            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'How to Play / ကစားနည်း',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    SegmentedButton<RuleMode>(
                      segments: const [
                        ButtonSegment<RuleMode>(
                          value: RuleMode.myanmar,
                          label: Text('Myanmar (ကျားကွက်)'),
                        ),
                        ButtonSegment<RuleMode>(
                          value: RuleMode.international,
                          label: Text('International'),
                        ),
                      ],
                      selected: <RuleMode>{viewingMode},
                      showSelectedIcon: false,
                      onSelectionChanged: (Set<RuleMode> selection) {
                        setSheetState(() {
                          viewingMode = selection.first;
                        });
                      },
                    ),
                    const SizedBox(height: 16),
                    if (isMyanmar) ...const [
                      _RuleRow(
                        icon: Icons.north_east_rounded,
                        title: 'Normal Piece (ကျား)',
                        description:
                            'Moves 1 square diagonally forward. Captures forward only over an adjacent enemy piece (no backward capture).\n'
                            'ရှေ့သို့ ထောင့်ဖြတ် ၁ ကွက်ရွှေ့နိုင်ပြီး ရှေ့ဘက်တစ်ဖက်တည်းသာ ခုန်စားနိုင်ပါသည်။',
                      ),
                      SizedBox(height: 12),
                      _RuleRow(
                        icon: Icons.bolt_rounded,
                        title: 'Maximum Capture Rule (အများဆုံးစားရမည်)',
                        description:
                            'Captures are mandatory, and you must pick a sequence that captures the maximum number of pieces. Captured pieces are removed immediately during multi-jumps.\n'
                            'စားစရာရှိလျှင် မဖြစ်မနေစားရမည်ဖြစ်ပြီး အကောင်အများဆုံး စားနိုင်သောလမ်းကြောင်းကိုသာ ရွေးရပါမည်။',
                      ),
                      SizedBox(height: 12),
                      _RuleRow(
                        icon: Icons.workspace_premium_rounded,
                        title: 'Flying King (ကင်းပျံ)',
                        description:
                            'A piece ending its turn on the farthest row becomes a King. Flying Kings slide any distance diagonally and capture enemies at any distance, landing on any empty square beyond.\n'
                            'တစ်ဖက်နောက်ဆုံးတန်းတွင် အလှည့်ပြီးဆုံးပါက ကင်းဖြစ်ပြီး ထောင့်ဖြတ်အကွာအဝေးမရွေး ရွှေ့စားနိုင်ပါသည်။',
                      ),
                      SizedBox(height: 12),
                      _RuleRow(
                        icon: Icons.handshake_outlined,
                        title: 'Win & Draw (အနိုင်နှင့် သရေ)',
                        description:
                            'Capture all enemy pieces or block all enemy moves to win. 25 consecutive king-only moves per side without a capture results in a draw.\n'
                            'ပြိုင်ဘက်အကောင်ကုန်လျှင် သို့မဟုတ် ရွှေ့စရာမရှိလျှင် နိုင်ပါသည်။',
                      ),
                    ] else ...const [
                      _RuleRow(
                        icon: Icons.north_east_rounded,
                        title: 'Standard Movement',
                        description:
                            'Regular pieces move diagonally forward by one dark square. Red moves first.',
                      ),
                      SizedBox(height: 12),
                      _RuleRow(
                        icon: Icons.bolt_rounded,
                        title: 'Mandatory Captures',
                        description:
                            'If any jump capture is available, you must take a capture move. Capturable paths glow yellow.',
                      ),
                      SizedBox(height: 12),
                      _RuleRow(
                        icon: Icons.repeat_rounded,
                        title: 'Multi-Jumps (Chain Captures)',
                        description:
                            'If another jump is immediately available after landing, continue jumping with the same piece.',
                      ),
                      SizedBox(height: 12),
                      _RuleRow(
                        icon: Icons.workspace_premium_rounded,
                        title: 'King Promotion',
                        description:
                            'Reaching the opponent\'s back row crowns a piece as a King (ending the turn). Kings move and capture 1 square diagonally forward or backward.',
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final ModeStats activeStats = _settings.statsFor(_settings.ruleMode);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Header Emblem & Title
                  Column(
                    children: [
                      _HomeEmblem(boardTheme: _settings.boardTheme),
                      const SizedBox(height: 14),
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
                  const SizedBox(height: 20),

                  // Rule Mode Selector: Myanmar (ကျားကွက်) vs International
                  Card(
                    elevation: 0,
                    color: colorScheme.surfaceContainerHigh,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide(
                        color: colorScheme.primary.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.gavel_rounded,
                                size: 20,
                                color: colorScheme.primary,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Game Rules',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const Spacer(),
                              if (activeStats.gamesPlayed > 0)
                                Text(
                                  'W ${activeStats.wins} • L ${activeStats.losses} • D ${activeStats.draws}',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          SegmentedButton<RuleMode>(
                            segments: const [
                              ButtonSegment<RuleMode>(
                                value: RuleMode.myanmar,
                                label: Text('Myanmar (ကျားကွက်)'),
                              ),
                              ButtonSegment<RuleMode>(
                                value: RuleMode.international,
                                label: Text('International'),
                              ),
                            ],
                            selected: <RuleMode>{_settings.ruleMode},
                            showSelectedIcon: false,
                            onSelectionChanged: (Set<RuleMode> selection) {
                              _selectRuleMode(selection.first);
                            },
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _settings.ruleMode.subtitle,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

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
                          const SizedBox(height: 14),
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
                              if (_settings.hapticsEnabled) {
                                HapticFeedback.selectionClick();
                              }
                              setState(() {
                                _selectedDifficulty = selection.first;
                              });
                            },
                          ),
                          const SizedBox(height: 14),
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
                  const SizedBox(height: 14),

                  // Preferences: Board Theme, Haptics & Optional House Rule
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
                                selected:
                                    _settings.boardTheme == BoardTheme.warmWood,
                                onSelected: (_) =>
                                    _selectBoardTheme(BoardTheme.warmWood),
                              ),
                              const SizedBox(width: 6),
                              ChoiceChip(
                                label: const Text('Emerald'),
                                selected: _settings.boardTheme ==
                                    BoardTheme.slateEmerald,
                                onSelected: (_) =>
                                    _selectBoardTheme(BoardTheme.slateEmerald),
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
                                value: _settings.hapticsEnabled,
                                onChanged: _toggleHaptics,
                              ),
                            ],
                          ),
                          if (_settings.ruleMode == RuleMode.myanmar) ...[
                            const Divider(height: 18),
                            Row(
                              children: [
                                const Icon(Icons.rule_rounded, size: 20),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Missed Capture Penalty',
                                        style:
                                            theme.textTheme.bodyMedium?.copyWith(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        'House rule: remove piece instead of forcing capture',
                                        style:
                                            theme.textTheme.labelSmall?.copyWith(
                                          color: colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Switch(
                                  value: _settings.missedCapturePenalty,
                                  onChanged: _toggleMissedCapturePenalty,
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),

                  Center(
                    child: TextButton.icon(
                      onPressed: _showRulesSheet,
                      icon: const Icon(Icons.menu_book_rounded, size: 18),
                      label: const Text('How to Play / ကစားနည်း'),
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
      width: 84,
      height: 84,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: frame,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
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
                        size: 34,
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
                        size: 34,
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
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
