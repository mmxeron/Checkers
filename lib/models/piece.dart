import 'package:flutter/foundation.dart';
import 'player_color.dart';

@immutable
class Piece {
  const Piece({
    required this.id,
    required this.color,
    this.isKing = false,
  });

  final String id;
  final PlayerColor color;
  final bool isKing;

  Piece copyWith({
    String? id,
    PlayerColor? color,
    bool? isKing,
  }) {
    return Piece(
      id: id ?? this.id,
      color: color ?? this.color,
      isKing: isKing ?? this.isKing,
    );
  }

  Piece promote() => isKing ? this : copyWith(isKing: true);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Piece &&
          id == other.id &&
          color == other.color &&
          isKing == other.isKing;

  @override
  int get hashCode => Object.hash(id, color, isKing);

  @override
  String toString() => 'Piece($id, ${color.name}, king: $isKing)';
}
