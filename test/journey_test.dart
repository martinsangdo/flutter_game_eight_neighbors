import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:eight_neighbors/game/journey.dart';
import 'package:eight_neighbors/game/levels.dart';
import 'package:eight_neighbors/models/game_models.dart';
import 'package:eight_neighbors/services/journey_progress.dart';
import 'solutions.dart';

void main() {
  test('folded matches and locks survive gravity and do not clear early', () {
    const level =
        JourneyLevel(21, 3, BoardTemplate.rectangle, '0au......', 3, 3, 0);
    final run = JourneyRun(level);
    // Empty playable slots below the lock, unlike the inactive mask cells.
    run.engine.board[1][2].isActive = true;
    run.engine.board[2][2].isActive = true;
    expect(run.tap(0, 2), false);
    expect(run.spent, 0);
    expect(run.tap(0, 0), true);
    expect(run.cleared, 0);
    expect(run.tap(0, 0), true);
    expect(run.cleared, 2);
    expect(run.engine.board[2][2].barrier, BarrierType.none);
    expect(run.engine.board[2][2].hasShape, true);
    expect(run.won, false);
  });
  test('a last move can win and running out of rotations blocks further turns',
      () {
    const level =
        JourneyLevel(100, 2, BoardTemplate.rectangle, 'aaAA', 1, 0, 0);
    final run = JourneyRun(level);
    expect(run.rotate(true), true);
    expect(run.rotate(false), true);
    expect(run.rotate(true), false);
    run.spent = level.budget - 1;
    expect(run.tap(0, 0), true);
    expect(run.won, true);
    expect(run.lost, false);
    expect(run.stars, 1);
  });
  test('failure at zero moves prevents more actions and retry resets the board',
      () {
    const level =
        JourneyLevel(100, 2, BoardTemplate.rectangle, 'aaBB', 1, 0, 0);
    final run = JourneyRun(level)..spent = level.budget - 1;
    expect(run.tap(0, 0), true);
    expect(run.lost, true);
    expect(run.tap(1, 0), false);
    expect(run.rotate(false), false);
    expect(JourneyRun(level).moves, level.budget);
  });
  test('100 unique, three-star solvable boards across every template', () {
    expect(levels.length, 100);
    expect(solutions.length, 100);
    expect(levels.map((l) => l.tiles).toSet().length, 100);
    expect(levels.map((l) => l.layout).toSet(), BoardTemplate.values.toSet());
    for (int i = 0; i < 100; i++) {
      final l = levels[i];
      expect(l.number, i + 1);
      expect(l.tiles.length, l.size * l.size);
      final run = JourneyRun(l);
      for (final action in solutions[i]) {
        expect(
            action < 0
                ? run.rotate(action == -2)
                : run.tap(action ~/ l.size, action % l.size),
            isTrue,
            reason: 'Level ${i + 1} action $action');
      }
      expect(run.won, isTrue, reason: 'Level ${i + 1}');
      expect(run.stars, 3);
      expect(run.rotate(true), false);
    }
  });
  test('unlock order, improvements, replays, collection and save reload',
      () async {
    SharedPreferences.setMockInitialValues({});
    final p = JourneyProgress();
    await p.load();
    expect(p.current, 1);
    await expectLater(p.finish(2, 3), throwsArgumentError);
    for (int i = 1; i <= 100; i++) {
      await p.finish(i, 1);
      await p.finish(i, 3);
      await p.finish(i, 2);
      expect(p.total, i * 3);
    }
    final restored = JourneyProgress();
    await restored.load();
    expect(restored.current, 100);
    expect(restored.total, 300);
    for (int i = 0; i < 10; i++) {
      expect(restored.folds(i), 10);
    }
  });
}
