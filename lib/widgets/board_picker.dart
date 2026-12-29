import 'package:flutter/material.dart';
import '../models/game_models.dart';

class BoardPicker extends StatelessWidget {
  final BoardTemplate selected;
  final ValueChanged<BoardTemplate> onChanged;
  const BoardPicker(this.selected, this.onChanged, {super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Choose a board · ${BoardTemplate.values.length} options',
          style: const TextStyle(fontWeight: FontWeight.bold)),
      const SizedBox(height: 10),
      LayoutBuilder(builder: (context, bounds) {
        final columns =
            (bounds.maxWidth / MediaQuery.textScalerOf(context).scale(68))
                .floor()
                .clamp(1, 4);
        return Wrap(spacing: 6, runSpacing: 6, children: [
          for (final shape in BoardTemplate.values)
            SizedBox(
              width: (bounds.maxWidth + 6) / columns - 6,
              child: Semantics(
                selected: selected == shape,
                button: true,
                child: Material(
                  color: selected == shape
                      ? colors.primary
                      : colors.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => onChanged(shape),
                    child: _tile(
                        shape,
                        selected == shape
                            ? colors.onPrimary
                            : colors.onSurface),
                  ),
                ),
              ),
            )
        ]);
      })
    ]);
  }

  Widget _tile(BoardTemplate shape, Color color) => Stack(children: [
        Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 3),
            child: Column(children: [
              Center(
                  child: CustomPaint(
                      size: const Size.square(27),
                      painter: _Preview(shape, color))),
              const SizedBox(height: 6),
              Text('${shape.name[0].toUpperCase()}${shape.name.substring(1)}',
                  style: TextStyle(
                      fontSize: 11, fontWeight: FontWeight.bold, color: color)),
            ])),
        if (selected == shape)
          Positioned(
              top: 3,
              right: 3,
              child: Icon(Icons.check, size: 14, color: color))
      ]);
}

// Each row is a five-bit silhouette of the board.
class _Preview extends CustomPainter {
  final BoardTemplate shape;
  final Color color;
  _Preview(this.shape, this.color);
  @override
  void paint(Canvas canvas, Size size) {
    final rows = switch (shape) {
      BoardTemplate.rectangle => [31, 31, 31, 31, 31],
      BoardTemplate.diamond => [4, 14, 31, 14, 4],
      BoardTemplate.cross => [4, 4, 31, 4, 4],
      BoardTemplate.circle => [14, 31, 31, 31, 14],
      BoardTemplate.staircase => [1, 3, 7, 15, 31],
      BoardTemplate.corners => [27, 27, 0, 27, 27],
      BoardTemplate.triangle => [16, 24, 28, 30, 31],
      BoardTemplate.random => [21, 11, 28, 19, 13],
    };
    final paint = Paint()..color = color;
    final step = size.width / 5;
    for (var y = 0; y < 5; y++) {
      for (var x = 0; x < 5; x++) {
        if (rows[y] & (16 >> x) != 0) {
          canvas.drawRRect(
              RRect.fromRectAndRadius(
                  Rect.fromLTWH(x * step, y * step, step - 1, step - 1),
                  const Radius.circular(1)),
              paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_Preview oldDelegate) =>
      oldDelegate.shape != shape || oldDelegate.color != color;
}
