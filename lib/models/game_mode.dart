enum GameMode {
  vsBot,
  twoPlayers,
}

enum GameStatus {
  playing,
  redWon,
  blackWon,
  draw;

  bool get isGameOver => this != GameStatus.playing;
}

enum BoardTheme {
  warmWood(label: 'Warm Wood'),
  slateEmerald(label: 'Slate & Emerald');

  const BoardTheme({required this.label});

  final String label;
}
