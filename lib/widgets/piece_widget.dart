import 'package:material_ui/material_ui.dart';

import '../models/piece.dart';
import '../models/player_color.dart';

class PieceWidget extends StatelessWidget {
  const PieceWidget({
    super.key,
    required this.piece,
    required this.size,
    this.isSelected = false,
    this.isMandatoryMover = false,
  });

  final Piece piece;
  final double size;
  final bool isSelected;
  final bool isMandatoryMover;

  @override
  Widget build(BuildContext context) {
    final bool isRed = piece.color == PlayerColor.red;

    final List<Color> bodyGradient = isRed
        ? const [Color(0xFFF87171), Color(0xFFDC2626), Color(0xFF991B1B)]
        : const [Color(0xFF64748B), Color(0xFF1E293B), Color(0xFF0B1120)];

    final Color outerBorderColor = isRed
        ? const Color(0xFFFCA5A5)
        : const Color(0xFF94A3B8);

    final Color innerRingColor = isRed
        ? const Color(0xFF7F1D1D).withValues(alpha: 0.55)
        : const Color(0xFF94A3B8).withValues(alpha: 0.35);

    final double diameter = size * 0.80;

    return AnimatedScale(
      scale: isSelected ? 1.09 : 1.0,
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
      child: Center(
        child: Container(
          width: diameter,
          height: diameter,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              center: const Alignment(-0.3, -0.35),
              radius: 0.95,
              colors: bodyGradient,
              stops: const [0.0, 0.55, 1.0],
            ),
            border: Border.all(
              color: isSelected
                  ? const Color(0xFFFDE047)
                  : isMandatoryMover
                      ? const Color(0xFFFBBF24)
                      : outerBorderColor.withValues(alpha: 0.65),
              width: isSelected ? 3.0 : (isMandatoryMover ? 2.4 : 1.5),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isSelected ? 0.50 : 0.38),
                blurRadius: isSelected ? 10 : 5,
                offset: Offset(0, isSelected ? 4 : 2.5),
              ),
              if (isSelected)
                BoxShadow(
                  color: const Color(0xFFFDE047).withValues(alpha: 0.55),
                  blurRadius: 12,
                  spreadRadius: 1.5,
                )
              else if (isMandatoryMover)
                BoxShadow(
                  color: const Color(0xFFFBBF24).withValues(alpha: 0.35),
                  blurRadius: 8,
                  spreadRadius: 0.5,
                ),
            ],
          ),
          child: Center(
            child: Container(
              width: diameter * 0.72,
              height: diameter * 0.72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: innerRingColor,
                  width: 1.6,
                ),
              ),
              child: piece.isKing
                  ? Center(
                      child: CustomPaint(
                        size: Size(diameter * 0.44, diameter * 0.36),
                        painter: _CrownPainter(),
                      ),
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}

class _CrownPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;

    final Path path = Path()
      ..moveTo(w * 0.08, h * 0.88)
      ..lineTo(w * 0.02, h * 0.28)
      ..lineTo(w * 0.30, h * 0.52)
      ..lineTo(w * 0.50, h * 0.12)
      ..lineTo(w * 0.70, h * 0.52)
      ..lineTo(w * 0.98, h * 0.28)
      ..lineTo(w * 0.92, h * 0.88)
      ..close();

    final Paint shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.35)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2);
    canvas.drawPath(path.shift(const Offset(0, 1.2)), shadowPaint);

    final Paint fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: const [Color(0xFFFEF08A), Color(0xFFF59E0B)],
      ).createShader(Rect.fromLTWH(0, 0, w, h))
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, fillPaint);

    final Paint strokePaint = Paint()
      ..color = const Color(0xFF92400E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, strokePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
