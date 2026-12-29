import '../widgets/banner_ad_widget.dart';
import 'package:flutter/material.dart';
import '../services/journey_progress.dart';
import '../game/journey.dart';
import '../game/levels.dart';
import '../widgets/chapter_art.dart';
import '../models/game_models.dart';
import '../widgets/paper.dart';
import 'journey_play.dart';

class JourneyMap extends StatefulWidget {
  final JourneyProgress progress;
  final bool collection;
  const JourneyMap(
      {super.key, required this.progress, this.collection = false});
  @override
  State<JourneyMap> createState() => _JourneyMapState();
}

class _JourneyMapState extends State<JourneyMap> {
  JourneyProgress get progress => widget.progress;
  late int selected = progress.current;
  late bool collection = widget.collection;
  int get chapter => (selected - 1) ~/ 10;
  void selectChapter(int i) => setState(() {
        selected = progress.current.clamp(i * 10 + 1, i * 10 + 10);
        collection = false;
      });
  Future<void> play() async {
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => JourneyPlay(progress: progress, number: selected)));
    if (mounted) setState(() => selected = progress.current);
  }

  @override
  Widget build(BuildContext context) => Theme(
      data: PaperTheme.zen.material,
      child: Scaffold(
          appBar: AppBar(
              title: Text(collection ? 'Collection' : 'Origami Journey'),
              actions: [
                Text('${progress.total}/300'),
                const Icon(Icons.star_rounded,
                    color: Color(0xffce8716), size: 20),
                IconButton(
                    tooltip: collection ? 'Level map' : 'Collection',
                    onPressed: () => setState(() => collection = !collection),
                    icon: Icon(collection
                        ? Icons.map_outlined
                        : Icons.collections_bookmark_outlined))
              ]),
          body: SafeArea(
              child: Center(
                  child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 540),
                      child: SingleChildScrollView(
                          key: ValueKey(collection),
                          padding: const EdgeInsets.all(16),
                          child: collection ? _gallery() : _map())))),
          bottomNavigationBar: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SafeArea(
                    top: false,
                    bottom: false,
                    child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
                        child: FilledButton(
                            onPressed: collection
                                ? () =>
                                    selectChapter((progress.current - 1) ~/ 10)
                                : selected <= progress.current
                                    ? play
                                    : null,
                            child: Text(collection
                                ? 'Continue Journey'
                                : selected > progress.current
                                    ? 'Finish level ${selected - 1} first'
                                    : selected <= progress.completed
                                        ? 'Replay level $selected'
                                        : 'Play level $selected')))),
                const BannerAdWidget()
              ])));
  Widget _gallery() => Column(children: [
        Text(
            '${progress.completed ~/ 10} of 10 animals · ${progress.completed} folds',
            style: const TextStyle(fontSize: 19)),
        const SizedBox(height: 8),
        for (int i = 0; i < chapters.length; i++)
          Card(
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                  onTap: () => selectChapter(i),
                  child: Column(children: [
                    ChapterArt(i, folds: progress.folds(i)),
                    ListTile(
                        title: Text(chapters[i].$2),
                        subtitle: Text(
                            '${chapters[i].$1} · ${progress.folds(i)}/10 folds'),
                        trailing: Icon(progress.folds(i) == 10
                            ? Icons.verified
                            : progress.current <= i * 10
                                ? Icons.lock_outline
                                : Icons.arrow_forward)),
                    LinearProgressIndicator(value: progress.folds(i) / 10)
                  ])))
      ]);
  Widget _map() {
    final level = levels[selected - 1];
    return Column(children: [
      Row(children: [
        IconButton(
            tooltip: 'Previous chapter',
            onPressed: chapter == 0 ? null : () => selectChapter(chapter - 1),
            icon: const Icon(Icons.chevron_left)),
        Expanded(
            child: Column(children: [
          Text('CHAPTER ${chapter + 1} OF ${chapters.length}',
              style: const TextStyle(letterSpacing: 2, fontSize: 12)),
          Text(chapters[chapter].$1,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold))
        ])),
        IconButton(
            tooltip: 'Next chapter',
            onPressed: chapter == chapters.length - 1
                ? null
                : () => selectChapter(chapter + 1),
            icon: const Icon(Icons.chevron_right))
      ]),
      const SizedBox(height: 12),
      ClipRRect(
          borderRadius: BorderRadius.circular(14), child: ChapterArt(chapter)),
      const SizedBox(height: 10),
      Text(
          '${chapters[chapter].$2}  ·  ${progress.folds(chapter)} of 10 folds'),
      const SizedBox(height: 18),
      CustomPaint(
          painter: const _Trail(),
          child: Column(children: [
            for (int row = 0; row < 2; row++)
              Row(children: [
                for (int col = 0; col < 5; col++)
                  Expanded(
                      child:
                          _stop(chapter * 10 + (row == 0 ? col + 1 : 10 - col)))
              ])
          ])),
      const Divider(),
      Text('Level $selected',
          style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold)),
      Text(level.goal, textAlign: TextAlign.center),
      const SizedBox(height: 6),
      Text(
          '${selected >= 7 ? "${level.budget} moves" : "Unlimited moves"}  ·  ${level.rotations} rotations'),
      const SizedBox(height: 6),
      const StarRating(3),
      Text('Finish in ${level.par} moves or fewer with a rotation left.',
          textAlign: TextAlign.center)
    ]);
  }

  Widget _stop(int n) {
    final locked = n > progress.current;
    return SizedBox(
        height: 86,
        child: Column(children: [
          Semantics(
              label: 'Level $n',
              selected: selected == n,
              child: IconButton.filled(
                  style: IconButton.styleFrom(
                      backgroundColor:
                          selected == n ? const Color(0xffb03826) : null),
                  onPressed: locked ? null : () => setState(() => selected = n),
                  icon: locked
                      ? const Icon(Icons.lock_outline, size: 17)
                      : Text('$n',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.bold)))),
          if (!locked)
            FittedBox(child: StarRating(progress.stars(n)))
          else
            Text('$n')
        ]));
  }
}

class _Trail extends CustomPainter {
  const _Trail();
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final path = Path()
      ..moveTo(w * .1, 24)
      ..lineTo(w * .9, 24)
      ..cubicTo(w * 1.025, 24, w * 1.025, 110, w * .9, 110)
      ..lineTo(w * .1, 110);
    final metric = path.computeMetrics().first;
    for (double d = 0; d < metric.length; d += 8) {
      canvas.drawCircle(metric.getTangentForOffset(d)!.position, 1.65,
          Paint()..color = const Color(0xff997651));
    }
  }

  @override
  bool shouldRepaint(_Trail old) => false;
}
