import 'package:flutter/foundation.dart';

@immutable
class Position {
  const Position(this.row, this.col);

  final int row;
  final int col;

  bool get isValid => row >= 0 && row < 8 && col >= 0 && col < 8;

  /// Standard American/English Checkers dark squares satisfy (row + col) % 2 == 1,
  /// placing a dark square at the bottom-left corner (row 7, col 0).
  bool get isDarkSquare => (row + col).isOdd;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Position && row == other.row && col == other.col;

  @override
  int get hashCode => Object.hash(row, col);

  @override
  String toString() => 'Position($row, $col)';
}
