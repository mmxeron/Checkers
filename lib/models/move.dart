import 'package:flutter/foundation.dart';
import 'position.dart';

@immutable
class Move {
  const Move({
    required this.from,
    required this.to,
    this.capturedPosition,
  });

  final Position from;
  final Position to;
  final Position? capturedPosition;

  bool get isCapture => capturedPosition != null;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Move &&
          from == other.from &&
          to == other.to &&
          capturedPosition == other.capturedPosition;

  @override
  int get hashCode => Object.hash(from, to, capturedPosition);

  @override
  String toString() => isCapture
      ? 'Move($from -> $to, captures $capturedPosition)'
      : 'Move($from -> $to)';
}
