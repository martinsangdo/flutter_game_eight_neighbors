import '../widgets/banner_ad_widget.dart';
import 'dart:math';
import 'package:flutter/material.dart';
import '../game/journey.dart';
import '../game/levels.dart';
import '../models/game_models.dart';
import '../services/journey_progress.dart';
import '../services/ad_service.dart';
import '../services/sound_service.dart';
import '../widgets/chapter_art.dart';
import '../widgets/game_board.dart';
import '../widgets/paper.dart';

class JourneyPlay extends StatefulWidget {
  final int number;
  final JourneyProgress progress;
  final void Function(
      {required VoidCallback onRewarded,
      VoidCallback? onFailed})? showRewardedAd;
  const JourneyPlay(
      {super.key,
      this.showRewardedAd,
      required this.progress,
      required this.number});
  @override
  State<JourneyPlay> createState() => _JourneyPlayState();
}

class _JourneyPlayState extends State<JourneyPlay> {
  late JourneyRun run = JourneyRun(levels[widget.number - 1]);
  JourneyLevel get level => run.level;
  bool get hintsUnlocked => widget.progress.hintsUnlocked(level.number);
  bool busy = false, saving = false, failed = false;
  Set<String> popping = {}, hint = {};
  double angle = 0;
  bool get blocked => busy || run.won || run.lost;
  PaperTheme get paper => switch (level.chapter) {
        2 || 9 => PaperTheme.midnight,
        1 || 3 || 4 || 6 => PaperTheme.garden,
        _ => PaperTheme.zen
      };
  void start(int number) {
    setState(() {
      run = JourneyRun(levels[number - 1]);
      popping = {};
      hint = {};
      angle = 0;
      busy = false;
      failed = false;
    });
  }

  Future<void> save() async {
    setState(() {
      saving = true;
      failed = false;
    });
    bool saved;
    try {
      saved = await widget.progress.finish(level.number, run.stars);
    } catch (_) {
      saved = false;
    }
    if (mounted) {
      setState(() {
        saving = false;
        failed = !saved;
      });
    }
  }

  void update() {
    setState(() {
      busy = false;
      hint = {};
      popping = {};
      angle = 0;
    });
    if (run.won) {
      SoundService.instance.play(Sfx.win);
      save();
    } else if (run.lost) {
      SoundService.instance.play(Sfx.gameOver);
    }
  }

  Future<void> tap(int r, int c) async {
    if (blocked) return;
    final group = run.group(r, c);
    if (group.length < 2) {
      SoundService.instance.play(Sfx.invalid);
      return;
    }
    final folding = group
        .any((p) => run.engine.board[p[0]][p[1]].barrier == BarrierType.fold);
    setState(() {
      busy = true;
      final cells = {for (final p in group) '${p[0]},${p[1]}'};
      hint = folding ? cells : <String>{};
      popping = folding ? <String>{} : cells;
    });
    SoundService.instance.play(Sfx.pop);
    await Future<void>.delayed(const Duration(milliseconds: 210));
    if (!mounted) return;
    final previous = run.seals;
    run.tap(r, c);
    if (run.seals > previous && !run.won) SoundService.instance.play(Sfx.prize);
    update();
  }

  Future<void> rotate(bool right) async {
    if (blocked || run.rotations == 0) return;
    setState(() {
      busy = true;
      angle = right ? pi / 2 : -pi / 2;
      hint = {};
    });
    SoundService.instance.play(Sfx.rotate);
    await Future<void>.delayed(const Duration(milliseconds: 260));
    if (!mounted) return;
    run.rotate(right);
    update();
  }

  Future<void> showHint() async {
    final current = run;
    final best = current.engine.getBestMove();
    if (best == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Rotate to find a match')));
      return;
    }
    void reveal() {
      if (!mounted || run != current || blocked) return;
      setState(() => hint = {
            for (final p in current.group(best[0], best[1])) '${p[0]},${p[1]}'
          });
    }

    if (hintsUnlocked) {
      reveal();
      return;
    }
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Unlock hints?'),
        content: Text(
            'Watch one ad for unlimited hints on level ${level.number}, including retries.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Not now')),
          FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Watch ad')),
        ],
      ),
    );
    if (accepted != true || !mounted || run != current || blocked) return;
    final show = widget.showRewardedAd ?? AdService.instance.showRewardedAd;
    final progress = widget.progress;
    show(onRewarded: () async {
      final saved = progress.unlockHints(current.level.number);
      reveal();
      if (!await saved && mounted && run == current) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content:
                Text('Hints unlocked, but could not save for next time.')));
      }
    }, onFailed: () {
      if (!mounted || run != current) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ad not ready, try again soon')));
    });
  }

  @override
  Widget build(BuildContext context) => Theme(
      data: paper.material,
      child: PopScope(
          canPop: !saving,
          child: Scaffold(
              bottomNavigationBar: const BannerAdWidget(),
              appBar: AppBar(title: Text('Level ${level.number}'), actions: [
                IconButton(
                    tooltip: 'Restart level',
                    onPressed: blocked ? null : () => start(level.number),
                    icon: const Icon(Icons.refresh)),
                IconButton(
                    tooltip:
                        hintsUnlocked ? 'Show a large match' : 'Unlock hints',
                    onPressed: blocked ? null : showHint,
                    icon: Icon(hintsUnlocked
                        ? Icons.lightbulb
                        : Icons.lightbulb_outline))
              ]),
              body: SafeArea(child: LayoutBuilder(builder: (context, c) {
                if (run.won || run.lost) return result();
                final wide = c.maxWidth > c.maxHeight;
                final board = TweenAnimationBuilder<double>(
                    key: ValueKey((run, run.turned)),
                    tween: Tween(begin: 0, end: angle),
                    duration: const Duration(milliseconds: 250),
                    builder: (_, a, child) =>
                        Transform.rotate(angle: a, child: child),
                    child: GameBoard(
                        engine: run.engine,
                        onCellTap: tap,
                        highlightedCells: hint,
                        poppingCells: popping,
                        onSwipeLeft: () => rotate(false),
                        onSwipeRight: () => rotate(true)));
                final controls = Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      for (final right in [false, true])
                        IconButton.filled(
                            tooltip: right ? 'Rotate right' : 'Rotate left',
                            onPressed: busy || run.rotations == 0
                                ? null
                                : () => rotate(right),
                            icon: Icon(
                                right ? Icons.rotate_right : Icons.rotate_left))
                    ]);
                final stats = Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('Goal · ${run.status}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 19)),
                  Text(
                      '${run.limited ? run.moves : "Unlimited"} moves  ·  ${run.rotations} rotations',
                      textAlign: TextAlign.center),
                  Padding(
                      padding: const EdgeInsets.all(8),
                      child: Text(
                          !run.engine.hasValidMoves()
                              ? 'Rotate to find a match'
                              : level.number <= 3
                                  ? 'Tap 2+ matching neighbors, including diagonals.'
                                  : level.number >= 21
                                      ? '= Match twice. Clear next to a lock to open it.'
                                      : level.number >= 16
                                          ? 'Match a group marked = twice to clear it.'
                                          : 'Tap 2+ matching neighbors.',
                          textAlign: TextAlign.center))
                ]);
                if (wide) {
                  return Row(children: [
                    Expanded(child: board),
                    SizedBox(
                        width: min(230, c.maxWidth * .42),
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                          Flexible(child: SingleChildScrollView(child: stats)),
                          controls,
                          const SizedBox(height: 8)
                        ]))
                  ]);
                }
                final footer =
                    min(c.maxWidth / 2, c.maxHeight - c.maxWidth - 175);
                return Column(children: [
                  stats,
                  Expanded(
                      child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 5),
                          child: board)),
                  controls,
                  const SizedBox(height: 8),
                  if (footer > 70)
                    SizedBox(height: footer, child: ChapterArt(level.chapter))
                ]);
              })))));
  Widget result() {
    final win = run.won;
    final animal = chapters[level.chapter].$2;
    final completed = level.number % 10 == 0;
    return Center(
        child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(children: [
                  Text(
                      win
                          ? level.number == 100
                              ? 'Journey complete!'
                              : completed
                                  ? '$animal complete!'
                                  : 'Level complete'
                          : run.limited && run.moves == 0
                              ? 'Out of moves'
                              : 'No matches left',
                      style: const TextStyle(
                          fontSize: 28, fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center),
                  const SizedBox(height: 14),
                  if (win) ...[
                    Transform.scale(scale: 1.8, child: StarRating(run.stars)),
                    const SizedBox(height: 20),
                    TweenAnimationBuilder<double>(
                        duration: const Duration(milliseconds: 750),
                        tween: Tween(begin: 0, end: 1),
                        builder: (_, v, child) => Transform(
                            alignment: Alignment.center,
                            transform: Matrix4.rotationY((1 - v) * pi / 2),
                            child: child),
                        child: ChapterArt(level.chapter,
                            folds: max(widget.progress.folds(level.chapter),
                                (level.number - 1) % 10 + 1))),
                    Text(
                        '$animal · ${max(widget.progress.folds(level.chapter), (level.number - 1) % 10 + 1)}/10 folds'),
                  ] else
                    Text(level.goal),
                  const SizedBox(height: 12),
                  Text('${run.spent} moves · ${run.turned} rotations'),
                  const SizedBox(height: 16),
                  if (saving)
                    const CircularProgressIndicator()
                  else if (failed) ...[
                    const Text('Progress could not be saved.'),
                    FilledButton(
                        onPressed: save, child: const Text('Retry save'))
                  ] else ...[
                    if (win && level.number < 100)
                      FilledButton(
                          onPressed: () => start(level.number + 1),
                          child: Text('Play level ${level.number + 1}')),
                    OutlinedButton(
                        onPressed: () => start(level.number),
                        child: Text(win ? 'Replay' : 'Try again')),
                    TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Level map'))
                  ]
                ]))));
  }
}
