enum PlayerColor {
  red,
  black;

  PlayerColor get opponent =>
      this == PlayerColor.red ? PlayerColor.black : PlayerColor.red;

  String get label => this == PlayerColor.red ? 'Red' : 'Black';

  /// Forward row delta on the 8x8 board.
  /// Red starts at rows 5..7 and moves up (-1).
  /// Black starts at rows 0..2 and moves down (+1).
  int get forwardRowDelta => this == PlayerColor.red ? -1 : 1;

  /// Back row index where a regular piece promotes to a King.
  int get kingRow => this == PlayerColor.red ? 0 : 7;

  /// Starting home back row index for defensive evaluation.
  int get homeBackRow => this == PlayerColor.red ? 7 : 0;
}
