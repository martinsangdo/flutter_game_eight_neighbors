import '../game/journey.dart';
import '../game/levels.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/game_models.dart';
import '../services/journey_progress.dart';
import '../widgets/paper.dart';
import '../widgets/chapter_art.dart';
import '../widgets/banner_ad_widget.dart';
import 'journey_map.dart';

class SplashScreen extends StatelessWidget {
  final VoidCallback onStartGame, onSettings;
  final PaperTheme theme;
  final JourneyProgress progress;
  const SplashScreen(
      {super.key,
      required this.theme,
      required this.progress,
      required this.onStartGame,
      required this.onSettings});

  @override
  Widget build(BuildContext context) {
    void open(bool collection) => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) =>
            JourneyMap(progress: progress, collection: collection)));
    return AnnotatedRegion<SystemUiOverlayStyle>(
        value: theme.bars,
        child: Theme(
            data: theme.material,
            child: Scaffold(
                bottomNavigationBar: const BannerAdWidget(),
                body: SafeArea(
                    child: Center(
                        child: SingleChildScrollView(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 20, vertical: 16),
                            child: ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 480),
                                child: ListenableBuilder(
                                    listenable: progress,
                                    builder: (_, __) => Column(children: [
                                          Text(theme.label.toUpperCase(),
                                              style: TextStyle(
                                                  letterSpacing: 3,
                                                  color: theme.accent,
                                                  fontWeight: FontWeight.bold)),
                                          const SizedBox(height: 14),
                                          Text('Eight\nNeighbors',
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                  fontSize: 48,
                                                  height: 1.02,
                                                  fontWeight: FontWeight.bold,
                                                  color: theme.ink)),
                                          const SizedBox(height: 24),
                                          _ModeCard(
                                              'Classic Mode',
                                              '${BoardTemplate.values.length - 1} board shapes + Random',
                                              PaperScene(theme),
                                              onStartGame),
                                          const SizedBox(height: 14),
                                          _ModeCard(
                                              'Origami Journey',
                                              progress.completed == 100
                                                  ? 'Complete · ${progress.total}/300 stars'
                                                  : progress.completed == 0
                                                      ? '${chapters.length} chapters · ${levels.length} levels'
                                                      : 'Chapter ${(progress.current - 1) ~/ 10 + 1}/${chapters.length} · Level ${progress.current}/${levels.length}',
                                              ChapterArt(
                                                  (progress.current - 1) ~/ 10),
                                              () => open(false)),
                                          const SizedBox(height: 16),
                                          Wrap(
                                              alignment: WrapAlignment.center,
                                              children: [
                                                TextButton.icon(
                                                    onPressed: () => open(true),
                                                    icon: const Icon(Icons
                                                        .collections_bookmark_outlined),
                                                    label: const Text(
                                                        'Collection')),
                                                TextButton.icon(
                                                    onPressed: onSettings,
                                                    icon:
                                                        const Icon(Icons.tune),
                                                    label:
                                                        const Text('Settings'))
                                              ])
                                        ])))))))));
  }
}

class _ModeCard extends StatelessWidget {
  final String title, caption;
  final Widget art;
  final VoidCallback action;
  const _ModeCard(this.title, this.caption, this.art, this.action);
  @override
  Widget build(BuildContext context) => Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
          onTap: action,
          child: Column(children: [
            SizedBox(
                width: double.infinity,
                height: 104,
                child: FittedBox(
                    clipBehavior: Clip.hardEdge,
                    fit: BoxFit.cover,
                    child: SizedBox(width: 360, child: art))),
            ListTile(
                title: Text(title,
                    style: const TextStyle(
                        fontSize: 21, fontWeight: FontWeight.bold)),
                subtitle: Text(caption),
                trailing: const Icon(Icons.arrow_forward))
          ])));
}
