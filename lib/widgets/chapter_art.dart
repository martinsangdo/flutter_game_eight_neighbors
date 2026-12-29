import 'package:flutter/material.dart';
import '../game/journey.dart';

/// Ten borderless illustrations in two columns. Overscan hides atlas seams.
class ChapterArt extends StatelessWidget {
  final int chapter;
  final int folds;
  const ChapterArt(this.chapter, {super.key, this.folds = 10});
  @override
  Widget build(BuildContext context) => Semantics(
      label: chapters[chapter].$2,
      child: AspectRatio(
          aspectRatio: 2,
          child: ClipRect(
              child: Stack(fit: StackFit.expand, children: [
            FractionallySizedBox(
                widthFactor: 2.02,
                heightFactor: 5.05,
                alignment: Alignment(
                    chapter.isEven ? -.99 : .99, (chapter ~/ 2 - 2) * .498),
                child: Image.asset('assets/journey.png',
                    fit: BoxFit.fill, excludeFromSemantics: true)),
            if (folds < 10)
              Align(
                  alignment: Alignment.centerRight,
                  child: FractionallySizedBox(
                      widthFactor: 1 - folds / 10,
                      heightFactor: 1,
                      child: ColoredBox(
                          color: Theme.of(context)
                              .colorScheme
                              .surface
                              .withValues(alpha: .78)))),
          ]))));
}

class StarRating extends StatelessWidget {
  final int stars;
  const StarRating(this.stars, {super.key});
  @override
  Widget build(BuildContext context) => Semantics(
      label: '$stars of 3 stars',
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (int i = 0; i < 3; i++)
          Icon(i < stars ? Icons.star_rounded : Icons.star_outline_rounded,
              size: 16, color: const Color(0xffce8716))
      ]));
}
