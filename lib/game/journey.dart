import 'dart:math';
import '../models/game_models.dart';
import 'game_engine.dart';

const chapters = [
  ('Zen Origami', 'Crane'),
  ('Origami Garden', 'Rabbit'),
  ('Midnight Origami', 'Fox'),
  ('Bamboo Forest', 'Panda'),
  ('Sakura Spring', 'Butterfly'),
  ('Ocean Breeze', 'Whale'),
  ('Autumn Valley', 'Deer'),
  ('Winter Lake', 'Swan'),
  ('Floating Islands', 'Eagle'),
  ('Golden Summit', 'Dragon')
];

class JourneyLevel {
  final int number, size, par, clearTarget, groupTarget;
  final BoardTemplate layout;
  // A-F are seals, a-f ordinary pieces. Digits are folds, u-z are locks.
  final String tiles;
  const JourneyLevel(this.number, this.size, this.layout, this.tiles, this.par,
      this.clearTarget, this.groupTarget);
  int get chapter => (number - 1) ~/ 10;
  int get rotations => number < 21
      ? 4
      : number < 61
          ? 3
          : 2;
  int get budget =>
      par +
      (number < 31
          ? 5
          : number < 71
              ? 3
              : 2);
  int get seals => RegExp('[A-F]').allMatches(tiles).length;
  String get goal => [
        if (seals > 0) 'Collect $seals gold dots',
        if (clearTarget > 0) 'Clear $clearTarget pieces',
        if (groupTarget > 0) 'Match $groupTarget at once'
      ].join(' · ');
  GameEngine open() {
    final engine = GameEngine()
      ..rows = size
      ..cols = size
      ..template = layout;
    engine.board = List.generate(
        size,
        (r) => List.generate(size, (c) {
              final ch = tiles[r * size + c];
              if (ch == '.') return BoardCell();
              final index = 'abcdefABCDEF012345uvwxyz'.indexOf(ch);
              return BoardCell(
                  isActive: true,
                  shapeType: ShapeType.values[index % 6],
                  isPrize: index >= 6 && index < 12,
                  barrier: index >= 18
                      ? BarrierType.lock
                      : index >= 12
                          ? BarrierType.fold
                          : BarrierType.none);
            }));
    return engine;
  }
}

class JourneyRun {
  final JourneyLevel level;
  final GameEngine engine;
  int spent = 0, turned = 0, seals = 0, cleared = 0, biggest = 0;
  JourneyRun(this.level) : engine = level.open();
  int get moves => level.budget - spent;
  int get rotations => level.rotations - turned;
  bool get won =>
      seals >= level.seals &&
      cleared >= level.clearTarget &&
      biggest >= level.groupTarget;
  bool get limited => level.number >= 7;
  bool get lost =>
      !won &&
      ((limited && moves == 0) ||
          engine.isBoardEmpty ||
          (rotations == 0 && !engine.hasValidMoves()));
  int get stars => !won
      ? 0
      : spent > level.par + 1
          ? 1
          : spent <= level.par && rotations > 0
              ? 3
              : 2;
  String get status => [
        if (level.seals > 0) 'Collect gold dots $seals/${level.seals}',
        if (level.clearTarget > 0) 'Clear pieces $cleared/${level.clearTarget}',
        if (level.groupTarget > 0) 'Match at once $biggest/${level.groupTarget}'
      ].join(' · ');
  bool rotate(bool right) {
    if (won || lost || rotations == 0) return false;
    engine.rotateBoard(right ? 'right' : 'left');
    turned++;
    return true;
  }

  List<List<int>> group(int r, int c) {
    final type = engine.board[r][c].shapeType;
    return type == null
        ? <List<int>>[]
        : engine.findConnectedShapes(r, c, type);
  }

  bool tap(int r, int c) {
    if (won || lost) return false;
    final cells = group(r, c);
    if (cells.length < 2) return false;
    spent++;
    // A folded group opens on the first match and clears on the second.
    final folded = cells
        .where((p) => engine.board[p[0]][p[1]].barrier == BarrierType.fold)
        .toList();
    if (folded.isNotEmpty) {
      for (final p in folded) {
        engine.board[p[0]][p[1]].barrier = BarrierType.none;
      }
      return true;
    }
    // Find adjacent locks before gravity moves the pieces.
    final locks = <BoardCell>{};
    for (final p in cells) {
      for (int i = max(0, p[0] - 1); i <= min(engine.rows - 1, p[0] + 1); i++) {
        for (int j = max(0, p[1] - 1);
            j <= min(engine.cols - 1, p[1] + 1);
            j++) {
          final cell = engine.board[i][j];
          if (cell.barrier == BarrierType.lock) locks.add(cell);
        }
      }
    }
    // Retain the exact group found before unlocking, even for same-color locks.
    for (final p in cells) {
      final cell = engine.board[p[0]][p[1]];
      if (cell.isPrize) seals++;
      cell.shapeType = null;
    }
    for (final lock in locks) {
      lock.barrier = BarrierType.none;
    }
    engine.applyGravity();
    cleared += cells.length;
    biggest = max(biggest, cells.length);
    return true;
  }
}
