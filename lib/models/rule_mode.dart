/// Supported Checkers rule variants.
enum RuleMode {
  myanmar(
    storageKey: 'myanmar',
    displayName: 'Myanmar (ကျားကွက်)',
    shortName: 'Myanmar',
    subtitle: 'Flying kings • Maximum capture',
  ),
  international(
    storageKey: 'international',
    displayName: 'International',
    shortName: 'International',
    subtitle: 'Classic 8×8 American/English rules',
  );

  const RuleMode({
    required this.storageKey,
    required this.displayName,
    required this.shortName,
    required this.subtitle,
  });

  final String storageKey;
  final String displayName;
  final String shortName;
  final String subtitle;

  static RuleMode fromStorageKey(String? key) {
    for (final RuleMode mode in RuleMode.values) {
      if (mode.storageKey == key) return mode;
    }
    // Myanmar mode is the default for new installs / first launch.
    return RuleMode.myanmar;
  }
}
