import 'dart:math';
import 'package:eight_neighbors/game/game_engine.dart';
import 'package:eight_neighbors/models/game_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final template in BoardTemplate.values) {
    test('$template has a winning hint sequence for every Classic setting', () {
      final engine = GameEngine(seed: 127);
      for (var rows = 7; rows <= 15; rows += 2) {
        for (var cols = 7; cols <= 15; cols += 2) {
          for (var group = 2; group <= 5; group++) {
            engine.newBoard(
                rows: rows,
                cols: cols,
                template: template,
                minGroupSize: group);
            final description = '$rows x $cols, minimum $group';
            final pieces = engine.board
                .expand((row) => row)
                .where((cell) => cell.hasShape)
                .length;
            final target = min(10, pieces ~/ 5);
            expect(target, greaterThan(0));
            expect(engine.remainingPrizes, target);
            expect(engine.hasSnapshot, isFalse);
            expect(engine.score, 0);
            expect(engine.hasMadeMove, isFalse);
            var collected = 0;
            for (var turn = 0;
                turn < target && !engine.allPrizesCollected;
                turn++) {
              final move = engine.getBestMove();
              expect(move, isNotNull, reason: description);
              final result = engine.tapCell(move![0], move[1]);
              expect(result.cells.length, greaterThanOrEqualTo(group));
              collected += result.prizes;
            }
            expect(collected, target, reason: description);
            expect(engine.allPrizesCollected, isTrue, reason: description);
          }
        }
      }
    });
  }
}
