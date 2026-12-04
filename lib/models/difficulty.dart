enum Difficulty {
  easy(
    label: 'Easy',
    subtitle: 'Casual • Depth 1',
    depth: 1,
  ),
  medium(
    label: 'Medium',
    subtitle: 'Balanced • Depth 3',
    depth: 3,
  ),
  hard(
    label: 'Hard',
    subtitle: 'Strategic • Depth 5',
    depth: 5,
  );

  const Difficulty({
    required this.label,
    required this.subtitle,
    required this.depth,
  });

  final String label;
  final String subtitle;
  final int depth;
}
