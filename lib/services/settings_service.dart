import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/game_mode.dart';
import '../models/rule_mode.dart';

/// Abstract key-value storage backend so tests can inject an in-memory store
/// while Android uses native SharedPreferences with zero plugin symlinks.
abstract class KeyValueStore {
  Future<String?> getString(String key);
  Future<void> setString(String key, String value);
}

class InMemoryKeyValueStore implements KeyValueStore {
  final Map<String, String> _data = {};

  @override
  Future<String?> getString(String key) async => _data[key];

  @override
  Future<void> setString(String key, String value) async {
    _data[key] = value;
  }
}

class PlatformKeyValueStore implements KeyValueStore {
  PlatformKeyValueStore();

  static const MethodChannel _channel =
      MethodChannel('com.mmxeron.checkers/storage');
  final Map<String, String> _fallbackMemory = {};

  @override
  Future<String?> getString(String key) async {
    try {
      return await _channel.invokeMethod<String>(
        'getString',
        <String, Object>{'key': key},
      );
    } on MissingPluginException {
      return _fallbackMemory[key];
    } on PlatformException {
      return _fallbackMemory[key];
    }
  }

  @override
  Future<void> setString(String key, String value) async {
    _fallbackMemory[key] = value;
    try {
      await _channel.invokeMethod<bool>(
        'setString',
        <String, Object>{'key': key, 'value': value},
      );
    } on MissingPluginException {
      // Headless tests or non-Android platforms fall back to memory cleanly.
    } on PlatformException {
      // Keep fallback value in memory.
    }
  }
}

@immutable
class ModeStats {
  const ModeStats({
    this.wins = 0,
    this.losses = 0,
    this.draws = 0,
  });

  final int wins;
  final int losses;
  final int draws;

  int get gamesPlayed => wins + losses + draws;

  ModeStats copyWith({int? wins, int? losses, int? draws}) {
    return ModeStats(
      wins: wins ?? this.wins,
      losses: losses ?? this.losses,
      draws: draws ?? this.draws,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'wins': wins,
        'losses': losses,
        'draws': draws,
      };

  factory ModeStats.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const ModeStats();
    return ModeStats(
      wins: (json['wins'] as num?)?.toInt() ?? 0,
      losses: (json['losses'] as num?)?.toInt() ?? 0,
      draws: (json['draws'] as num?)?.toInt() ?? 0,
    );
  }
}

@immutable
class AppSettings {
  const AppSettings({
    this.ruleMode = RuleMode.myanmar,
    this.boardTheme = BoardTheme.warmWood,
    this.hapticsEnabled = true,
    this.missedCapturePenalty = false,
    this.statsByMode = const <RuleMode, ModeStats>{
      RuleMode.myanmar: ModeStats(),
      RuleMode.international: ModeStats(),
    },
  });

  final RuleMode ruleMode;
  final BoardTheme boardTheme;
  final bool hapticsEnabled;
  final bool missedCapturePenalty;
  final Map<RuleMode, ModeStats> statsByMode;

  ModeStats statsFor(RuleMode mode) => statsByMode[mode] ?? const ModeStats();

  AppSettings copyWith({
    RuleMode? ruleMode,
    BoardTheme? boardTheme,
    bool? hapticsEnabled,
    bool? missedCapturePenalty,
    Map<RuleMode, ModeStats>? statsByMode,
  }) {
    return AppSettings(
      ruleMode: ruleMode ?? this.ruleMode,
      boardTheme: boardTheme ?? this.boardTheme,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      missedCapturePenalty: missedCapturePenalty ?? this.missedCapturePenalty,
      statsByMode: statsByMode ?? this.statsByMode,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'ruleMode': ruleMode.storageKey,
        'boardTheme': boardTheme.name,
        'hapticsEnabled': hapticsEnabled,
        'missedCapturePenalty': missedCapturePenalty,
        'stats': <String, dynamic>{
          for (final RuleMode mode in RuleMode.values)
            mode.storageKey: statsFor(mode).toJson(),
        },
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final RuleMode mode = RuleMode.fromStorageKey(json['ruleMode'] as String?);
    final String? themeName = json['boardTheme'] as String?;
    final BoardTheme theme = BoardTheme.values.firstWhere(
      (BoardTheme t) => t.name == themeName,
      orElse: () => BoardTheme.warmWood,
    );

    final Map<String, dynamic>? rawStats =
        json['stats'] as Map<String, dynamic>?;
    final Map<RuleMode, ModeStats> statsMap = <RuleMode, ModeStats>{
      for (final RuleMode m in RuleMode.values)
        m: ModeStats.fromJson(rawStats?[m.storageKey] as Map<String, dynamic>?),
    };

    return AppSettings(
      ruleMode: mode,
      boardTheme: theme,
      hapticsEnabled: json['hapticsEnabled'] as bool? ?? true,
      missedCapturePenalty: json['missedCapturePenalty'] as bool? ?? false,
      statsByMode: statsMap,
    );
  }
}

class SettingsService {
  SettingsService({KeyValueStore? store})
      : _store = store ?? PlatformKeyValueStore();

  static final SettingsService instance = SettingsService();

  static const String _storageKey = 'checkers_app_settings_v1';

  final KeyValueStore _store;
  AppSettings _cached = const AppSettings();

  AppSettings get current => _cached;

  Future<AppSettings> load() async {
    final String? raw = await _store.getString(_storageKey);
    if (raw == null || raw.isEmpty) {
      _cached = const AppSettings();
      return _cached;
    }
    try {
      final dynamic decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        _cached = AppSettings.fromJson(decoded);
      }
    } catch (_) {
      _cached = const AppSettings();
    }
    return _cached;
  }

  Future<AppSettings> save(AppSettings settings) async {
    _cached = settings;
    await _store.setString(_storageKey, jsonEncode(settings.toJson()));
    return _cached;
  }

  Future<AppSettings> setRuleMode(RuleMode mode) =>
      save(_cached.copyWith(ruleMode: mode));

  Future<AppSettings> setBoardTheme(BoardTheme theme) =>
      save(_cached.copyWith(boardTheme: theme));

  Future<AppSettings> setHapticsEnabled(bool enabled) =>
      save(_cached.copyWith(hapticsEnabled: enabled));

  Future<AppSettings> setMissedCapturePenalty(bool enabled) =>
      save(_cached.copyWith(missedCapturePenalty: enabled));

  Future<AppSettings> recordGameResult({
    required RuleMode mode,
    required GameStatus status,
  }) async {
    if (!status.isGameOver) return _cached;
    final ModeStats prev = _cached.statsFor(mode);
    final ModeStats next = switch (status) {
      GameStatus.redWon => prev.copyWith(wins: prev.wins + 1),
      GameStatus.blackWon => prev.copyWith(losses: prev.losses + 1),
      GameStatus.draw => prev.copyWith(draws: prev.draws + 1),
      GameStatus.playing => prev,
    };

    final Map<RuleMode, ModeStats> updatedStats =
        Map<RuleMode, ModeStats>.from(_cached.statsByMode)..[mode] = next;

    return save(_cached.copyWith(statsByMode: updatedStats));
  }
}
