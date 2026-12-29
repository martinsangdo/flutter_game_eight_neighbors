import 'package:flutter/material.dart';
import '../models/game_models.dart';

/// Keep game identities stable while giving each a distinct paper silhouette.
extension PaperPiece on ShapeType {
  String get label => switch (this) {
        ShapeType.sphere => 'Heart',
        ShapeType.cube => 'Leaf',
        ShapeType.tetra => 'Boat',
        ShapeType.octa => 'Star',
        ShapeType.icosa => 'Butterfly',
        ShapeType.dodeca => 'Plane'
      };
  Color ink(bool dark) => Color((dark
      ? const [
          0xffff6964,
          0xff97df53,
          0xff65baff,
          0xffffc33e,
          0xffdb99ff,
          0xfffff5dc
        ]
      : const [
          0xffd52632,
          0xff348126,
          0xff075eb9,
          0xffdc7700,
          0xff913cad,
          0xff292936
        ])[index]);
}

// Coordinates on a 20-unit square. Cache the outline and crease across cells.
Path _polygon(List<int> points) {
  final path = Path()..moveTo(points[0].toDouble(), points[1].toDouble());
  for (int i = 2; i < points.length; i += 2) {
    path.lineTo(points[i].toDouble(), points[i + 1].toDouble());
  }
  return path..close();
}

final _pieces = <ShapeType, List<Path>>{
  ShapeType.sphere: [
    _polygon(
        [0, 5, 4, 1, 8, 1, 10, 4, 12, 1, 16, 1, 20, 5, 20, 10, 10, 20, 0, 10]),
    _polygon([10, 4, 12, 1, 16, 1, 20, 5, 20, 10, 10, 20])
  ],
  ShapeType.cube: [
    _polygon([0, 20, 3, 7, 10, 2, 20, 0, 17, 13, 10, 18]),
    _polygon([0, 20, 20, 0, 17, 13, 10, 18])
  ],
  ShapeType.tetra: [
    _polygon([0, 14, 20, 14, 16, 20, 4, 20])
      ..addPath(_polygon([2, 12, 10, 0, 10, 12]), Offset.zero)
      ..addPath(_polygon([12, 3, 19, 12, 12, 12]), Offset.zero),
    _polygon([0, 14, 20, 14, 16, 20, 4, 20])
  ],
  ShapeType.octa: [
    _polygon([
      10,
      0,
      13,
      6,
      21,
      7,
      15,
      12,
      17,
      20,
      10,
      16,
      3,
      20,
      5,
      12,
      -1,
      7,
      7,
      6
    ]),
    _polygon([10, 0, 13, 6, 21, 7, 10, 10, 3, 20, 5, 12, 10, 10])
  ],
  ShapeType.icosa: [
    _polygon([
      0,
      1,
      6,
      3,
      10,
      8,
      14,
      3,
      20,
      1,
      19,
      9,
      16,
      11,
      19,
      16,
      14,
      20,
      10,
      15,
      6,
      20,
      1,
      16,
      4,
      11,
      1,
      9
    ]),
    _polygon([4, 11, 10, 8, 16, 11, 19, 16, 14, 20, 10, 15, 6, 20, 1, 16])
  ],
  ShapeType.dodeca: [
    _polygon([0, 8, 20, 0, 13, 20, 8, 13]),
    _polygon([0, 8, 20, 0, 8, 13])
  ],
};

class ShapePainter extends CustomPainter {
  final ShapeType type;
  final BarrierType barrier;
  final bool dark, highlighted, isPrize;
  const ShapePainter(
      {required this.type,
      this.barrier = BarrierType.none,
      required this.dark,
      this.highlighted = false,
      this.isPrize = false});
  @override
  void paint(Canvas canvas, Size size) {
    final paths = _pieces[type]!;
    final paint = Paint();
    canvas.save();
    canvas.scale(size.shortestSide / 24);
    canvas.translate(2, 2);
    if (highlighted) {
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              const Rect.fromLTWH(-1, -1, 22, 22), const Radius.circular(4)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..color = dark ? Colors.white : Colors.black);
    }
    if (size.width >= 30) {
      canvas.drawShadow(paths.first, Colors.black54, 1, false);
    }
    canvas.drawPath(paths.first, paint..color = type.ink(dark));
    canvas.drawPath(paths.last, paint..color = const Color(0x35000000));
    if (barrier != BarrierType.none) {
      canvas.drawCircle(
          const Offset(5, 5), 5, paint..color = const Color(0xff402239));
      final mark = Paint()
        ..color = Colors.white
        ..strokeWidth = 1.4;
      if (barrier == BarrierType.fold) {
        canvas.drawLine(const Offset(2, 4), const Offset(8, 4), mark);
        canvas.drawLine(const Offset(2, 7), const Offset(8, 7), mark);
      } else {
        canvas.drawRect(const Rect.fromLTWH(2, 4, 6, 4), mark);
        canvas.drawCircle(
            const Offset(5, 4), 1.8, mark..style = PaintingStyle.stroke);
      }
    }
    if (isPrize) {
      const badge = Offset(17, 3);
      canvas.drawCircle(badge, 4, paint..color = const Color(0xff392516));
      canvas.drawCircle(badge, 2.7, paint..color = const Color(0xffffdc56));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(ShapePainter old) =>
      old.barrier != barrier ||
      old.type != type ||
      old.dark != dark ||
      old.isPrize != isPrize ||
      old.highlighted != highlighted;
}
