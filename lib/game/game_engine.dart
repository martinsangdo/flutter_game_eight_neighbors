// lib/game/game_engine.dart
import 'dart:async';
import 'dart:math';
import '../models/game_models.dart';

class GameEngine {
  List<List<BoardCell>> board = [];
  int rows = 9;
  int cols = 9;
  int minGroupSize = 2;
  BoardTemplate template = BoardTemplate.rectangle;
  int score = 0;
  bool hasMadeMove = false;
  final Random _rng;
  GameEngine({int? seed}) : _rng = Random(seed);

  // Hint highlight — set of "row,col" keys to glow
  Set<String> hintCells = {};
  Timer? _hintTimer;
  bool hintsUnlocked = false;

  // Snapshot for Continue-after-Game-Over
  List<List<BoardCell>>? _snapshotBoard;
  int _snapshotScore = 0;

  // ── Board Generation ─────────────────────────────────────────────────────

  void newBoard({
    required int rows,
    required int cols,
    required BoardTemplate template,
    required int minGroupSize,
    bool retrySameLevel = false,
  }) {
    if (!retrySameLevel) hintsUnlocked = false;
    this.rows = rows;
    this.cols = cols;
    this.template = template;
    this.minGroupSize = minGroupSize;
    score = 0;
    hasMadeMove = false;
    hintCells = {};
    _hintTimer?.cancel();
    _snapshotBoard = null;

    // Try ordinary random boards first. Never publish an unchecked last roll.
    for (var attempt = 0; attempt < 5; attempt++) {
      _generateBoard();
      if (_assignSolvablePrizes()) return;
    }
    _seedOpeningGroup();
    if (!_assignSolvablePrizes()) {
      throw StateError('Layout cannot support the requested group size');
    }
  }

  void _generateBoard() {
    final layout = _buildLayout(template, rows, cols);
    board = List.generate(rows, (r) => List.generate(cols, (c) {
      if (!layout[r][c]) return BoardCell(isActive: false);
      final st = ShapeType.values[_rng.nextInt(ShapeType.values.length)];
      return BoardCell(shapeType: st, isActive: true);
    }));
  }

  int get _prizeCount => min(10, board.expand((row) => row)
      .where((cell) => cell.hasShape).length ~/ 5);

  GameEngine _simulation() => GameEngine(seed: 0)
    ..rows = rows
    ..cols = cols
    ..minGroupSize = minGroupSize
    ..board = [for (final row in board) [for (final cell in row) cell.copyWith()]];

  bool _assignSolvablePrizes() {
    final count = _prizeCount;
    if (count == 0) return false;
    final simulation = _simulation();
    // Gravity packs each column into its active slots without reordering it.
    // Track original pieces bottom-up, even across holes in the layout.
    final slots = [
      for (var c = 0; c < cols; c++)
        [for (var r = rows - 1; r >= 0; r--) if (board[r][c].isActive) r]
    ];
    final origins = [
      for (var c = 0; c < cols; c++) [for (final r in slots[c]) board[r][c]]
    ];
    final reachable = <BoardCell>[];
    // Prize flags do not affect matches, gravity or hint tie-breaking.
    // Sample several moves so the dots aren't clustered in the opening group.
    for (var turn = 0; turn < count; turn++) {
      final move = simulation.getBestMove();
      if (move == null) break;
      final removed = simulation.tapCell(move[0], move[1]).cells;
      // Top first removes larger bottom-up indices before smaller ones.
      removed.sort((a,b) => a[0].compareTo(b[0]));
      for (final pos in removed) {
        final c = pos[1];
        reachable.add(origins[c].removeAt(slots[c].indexOf(pos[0])));
      }
    }
    if (reachable.length < count) return false;
    reachable.shuffle(_rng);
    for (final piece in reachable.take(count)) {
      piece.isPrize = true;
    }
    return true;
  }

  void _seedOpeningGroup() {
    // Random masks can consist entirely of disconnected islands. Ensure one
    // connected patch large enough for even the maximum ten prizes.
    if (template == BoardTemplate.random) {
      for (var r = 0; r < 2; r++) {
        for (var c = 0; c < 5; c++) {
          board[r][c] = BoardCell(isActive: true, shapeType: ShapeType.sphere);
        }
      }
    }
    final needed = max(minGroupSize, _prizeCount);
    final mask = _simulation();
    for (final cell in mask.board.expand((row) => row)) {
      if (cell.isActive) cell.shapeType = ShapeType.sphere;
    }
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        if (!board[r][c].isActive) continue;
        final connected = mask.findConnectedShapes(r, c, ShapeType.sphere);
        if (connected.length < needed) continue;
        // A breadth-first prefix stays connected.
        final type = board[r][c].shapeType;
        for (final pos in connected.take(needed)) {
          board[pos[0]][pos[1]].shapeType = type;
        }
        return;
      }
    }
  }

  List<List<bool>> _buildLayout(BoardTemplate t, int r, int c) {
    switch (t) {
      case BoardTemplate.rectangle:
        return List.generate(r, (_) => List.filled(c, true));
      case BoardTemplate.diamond:
        return _diamond(r, c);
      case BoardTemplate.cross:
        return _cross(r, c);
      case BoardTemplate.circle:
        return _circle(r, c);
      case BoardTemplate.staircase:
        return _staircase(r, c);
      case BoardTemplate.corners:
        return _corners(r, c);
      case BoardTemplate.triangle:
        return _triangle(r, c);
      case BoardTemplate.random:
        return List.generate(r, (_) => List.generate(c, (_) => _rng.nextDouble() > 0.4));
    }
  }

  List<List<bool>> _diamond(int r, int c) {
    final layout = List.generate(r, (_) => List.filled(c, false));
    final midR = r ~/ 2, midC = c ~/ 2;
    final maxDist = min(midR, midC);
    for (int i = 0; i < r; i++) {
      for (int j = 0; j < c; j++) {
        if ((i - midR).abs() + (j - midC).abs() <= maxDist) layout[i][j] = true;
      }
    }
    return layout;
  }

  List<List<bool>> _cross(int r, int c) {
    final layout = List.generate(r, (_) => List.filled(c, false));
    final midR = r ~/ 2, midC = c ~/ 2;
    final arm = max(1, min(r, c) ~/ 5);
    for (int i = 0; i < r; i++) {
      for (int j = 0; j < c; j++) {
        if ((i - midR).abs() <= arm || (j - midC).abs() <= arm) layout[i][j] = true;
      }
    }
    return layout;
  }

  List<List<bool>> _circle(int r, int c) {
    final layout = List.generate(r, (_) => List.filled(c, false));
    final cR = (r - 1) / 2, cC = (c - 1) / 2;
    final radius = min(r, c) / 2 - 0.5;
    for (int i = 0; i < r; i++) {
      for (int j = 0; j < c; j++) {
        if (sqrt(pow(i - cR, 2) + pow(j - cC, 2)) <= radius) layout[i][j] = true;
      }
    }
    return layout;
  }

  List<List<bool>> _staircase(int r, int c) {
    final layout = List.generate(r, (_) => List.filled(c, false));
    final nSteps = max(2, min(4, min(r, c) ~/ 4));
    final stepRows = (r / nSteps).ceil();
    final stepCols = (c / nSteps).ceil();
    for (int k = 0; k < nSteps; k++) {
      final rowStart = max(0, r - (k + 1) * stepRows);
      final rowEnd = r - k * stepRows - 1;
      if (rowEnd < 0) continue;
      final colStart = k * stepCols;
      if (colStart >= c) continue;
      for (int i = rowStart; i <= rowEnd; i++) {
        for (int j = colStart; j < c; j++) {
          layout[i][j] = true;
        }
      }
    }
    return layout;
  }

  List<List<bool>> _corners(int r, int c) {
    final layout = List.generate(r, (_) => List.filled(c, false));
    final M = min((r - 1) ~/ 2, (c - 1) ~/ 2);
    if (M < 1) return layout;
    final corners = [[0, 0], [0, c - M], [r - M, 0], [r - M, c - M]];
    for (final corner in corners) {
      for (int i = 0; i < M; i++) {
        for (int j = 0; j < M; j++) {
          layout[corner[0] + i][corner[1] + j] = true;
        }
      }
    }
    return layout;
  }

  List<List<bool>> _triangle(int r, int c) {
    return List.generate(r, (i) => List.generate(c, (j) => j * (r - 1) <= i * (c - 1)));
  }

  // ── Match Logic ───────────────────────────────────────────────────────────

  List<List<int>> findConnectedShapes(int startRow, int startCol, ShapeType type) {
    final visited = <String>{};
    final result = <List<int>>[];
    final queue = [[startRow, startCol]];
    while (queue.isNotEmpty) {
      final pos = queue.removeAt(0);
      final key = '${pos[0]},${pos[1]}';
      if (visited.contains(key)) continue;
      visited.add(key);
      final r = pos[0], c = pos[1];
      if (r < 0 || r >= rows || c < 0 || c >= cols) continue;
      final cell = board[r][c];
      if (cell.barrier == BarrierType.lock || !cell.hasShape || cell.shapeType != type) continue;
      result.add([r, c]);
      // 8 neighbors
      for (int dr = -1; dr <= 1; dr++) {
        for (int dc = -1; dc <= 1; dc++) {
          if (dr == 0 && dc == 0) continue;
          final nr = r + dr, nc = c + dc;
          final nk = '$nr,$nc';
          if (!visited.contains(nk)) queue.add([nr, nc]);
        }
      }
    }
    return result;
  }

  bool hasValidMoves() {
    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        final cell = board[r][c];
        if (cell.hasShape) {
          if (findConnectedShapes(r, c, cell.shapeType!).length >= minGroupSize) return true;
        }
      }
    }
    return false;
  }

  // ── Hint & Snapshot ───────────────────────────────────────────────────────

  /// Returns [row, col] of the cell in the largest valid group, or null.
  List<int>? getBestMove() {
    List<int>? bestCell;
    int bestSize = 0;
    final visited = List<bool>.filled(rows * cols, false);
    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        final cell = board[r][c];
        if (visited[r * cols + c] || !cell.hasShape) continue;
        final group = findConnectedShapes(r, c, cell.shapeType!);
        for (final pos in group) {
          visited[pos[0] * cols + pos[1]] = true;
        }
        if (group.length >= minGroupSize && group.length > bestSize) {
          bestSize = group.length;
          bestCell = [r, c];
        }
      }
    }
    return bestCell;
  }

  /// Highlights the best move group for 3 seconds, then clears.
  void showHint(void Function() onStateChanged) {
    _hintTimer?.cancel();
    hintCells = {};
    final best = getBestMove();
    if (best == null) return;
    final group = findConnectedShapes(best[0], best[1], board[best[0]][best[1]].shapeType!);
    hintCells = {for (final p in group) '${p[0]},${p[1]}'};
    onStateChanged();
    _hintTimer = Timer(const Duration(seconds: 3), () {
      hintCells = {};
      onStateChanged();
    });
  }

  void _saveSnapshot() {
    _snapshotBoard = List.generate(rows, (r) =>
      List.generate(cols, (c) {
        final cell = board[r][c];
        return BoardCell(
          barrier: cell.barrier,
          shapeType: cell.shapeType,
          isActive: cell.isActive,
          isPrize: cell.isPrize,
          prizeCollected: cell.prizeCollected,
        );
      }),
    );
    _snapshotScore = score;
  }

  bool get hasSnapshot => _snapshotBoard != null;

  void restoreSnapshot() {
    if (_snapshotBoard == null) return;
    board = _snapshotBoard!;
    score = _snapshotScore;
    _snapshotBoard = null;
    hintCells = {};
  }

  /// Returns (points, prizesCollected) - empty list means invalid tap
  ({int points, int prizes, List<List<int>> cells}) tapCell(int row, int col) {
    final cell = board[row][col];
    if (!cell.hasShape) return (points: 0, prizes: 0, cells: []);

    final connected = findConnectedShapes(row, col, cell.shapeType!);
    if (connected.length < minGroupSize) return (points: 0, prizes: 0, cells: []);

    _saveSnapshot();
    hasMadeMove = true;
    int prizesCollected = 0;

    for (final pos in connected) {
      final c = board[pos[0]][pos[1]];
      if (c.isPrize && !c.prizeCollected) {
        prizesCollected++;
        c.prizeCollected = true;
      }
      board[pos[0]][pos[1]].shapeType = null;
    }

    final basePoints = connected.length * connected.length;
    final bonus = prizesCollected * 50;
    final gained = basePoints + bonus;
    score += gained;

    applyGravity();
    return (points: gained, prizes: prizesCollected, cells: connected);
  }

  void applyGravity() {
    for (int c = 0; c < cols; c++) {
      // collect non-null shapes from bottom up
      final shapes = <ShapeType?>[];
      final barriers = <BarrierType>[];
      final prizes = <bool>[];
      final prizeCollected = <bool>[];
      final active = <bool>[];
      for (int r = rows - 1; r >= 0; r--) {
        final cell = board[r][c];
        if (cell.isActive) {
          active.add(true);
          if (cell.hasShape) {
            shapes.add(cell.shapeType);
            barriers.add(cell.barrier);
            prizes.add(cell.isPrize);
            prizeCollected.add(cell.prizeCollected);
          }
        }
      }
      int shapeIdx = 0;
      for (int r = rows - 1; r >= 0; r--) {
        if (board[r][c].isActive) {
          if (shapeIdx < shapes.length) {
            board[r][c].barrier = barriers[shapeIdx];
            board[r][c].shapeType = shapes[shapeIdx];
            board[r][c].isPrize = prizes[shapeIdx];
            board[r][c].prizeCollected = prizeCollected[shapeIdx];
            shapeIdx++;
          } else {
            board[r][c].barrier = BarrierType.none;
            board[r][c].shapeType = null;
            board[r][c].isPrize = false;
            board[r][c].prizeCollected = false;
          }
        }
      }
    }
  }

  // ── Board Rotation ────────────────────────────────────────────────────────

  void rotateBoard(String direction) {
    // direction: 'left' = 90° counter-clockwise, 'right' = 90° clockwise
    final newRows = cols;
    final newCols = rows;
    final newBoard = List.generate(newRows, (_) => List.generate(newCols, (_) => BoardCell()));

    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        final cell = board[r][c];
        int nr, nc;
        if (direction == 'right') {
          nr = c;
          nc = rows - 1 - r;
        } else {
          nr = newRows - 1 - c;
          nc = r;
        }
        newBoard[nr][nc] = BoardCell(
          barrier: cell.barrier,
          shapeType: cell.shapeType,
          isActive: cell.isActive,
          isPrize: cell.isPrize,
          prizeCollected: cell.prizeCollected,
        );
      }
    }

    rows = newRows;
    cols = newCols;
    board = newBoard;
    applyGravity();
  }

  // ── Win/Lose Checks ───────────────────────────────────────────────────────

  bool get isBoardEmpty {
    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        if (board[r][c].hasShape) return false;
      }
    }
    return true;
  }

  int get remainingPrizes => board
      .expand((row) => row)
      .where((cell) => cell.isPrize && !cell.prizeCollected)
      .length;

  bool get allPrizesCollected => remainingPrizes == 0;

  // ── Level Progression ─────────────────────────────────────────────────────

  static const int minSize = 7;
  static const int maxSize = 15;

  Map<String, int> bumpSize(int r, int c, String direction) {
    if (direction == 'larger') {
      if (r >= maxSize && c >= maxSize) return {'rows': r, 'cols': c};
      if (c < r) return {'rows': r, 'cols': c + 2};
      if (r < c) return {'rows': r + 2, 'cols': c};
      return c < maxSize ? {'rows': r, 'cols': c + 2} : {'rows': r + 2, 'cols': c};
    } else {
      if (r <= minSize && c <= minSize) return {'rows': r, 'cols': c};
      if (c > r) return {'rows': r, 'cols': c - 2};
      if (r > c) return {'rows': r - 2, 'cols': c};
      return r > minSize ? {'rows': r - 2, 'cols': c} : {'rows': r, 'cols': c - 2};
    }
  }

  bool canBump(int r, int c, String direction) {
    final after = bumpSize(r, c, direction);
    return after['rows'] != r || after['cols'] != c;
  }
}
