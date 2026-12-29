import 'package:eight_neighbors/screens/journey_play.dart';
import 'package:eight_neighbors/widgets/banner_ad_widget.dart';
import 'package:flutter/services.dart';
import 'package:eight_neighbors/services/journey_progress.dart';
import 'package:eight_neighbors/services/sound_service.dart';
import 'package:eight_neighbors/screens/journey_map.dart';
import 'package:eight_neighbors/widgets/game_board.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'solutions.dart';

void main() {
  testWidgets('Play first level, unlock second and inspect collection',
      (t) async {
    t.binding.defaultBinaryMessenger.setMockMessageHandler(
        'plugins.flutter.io/google_mobile_ads',
        (m) async => const StandardMethodCodec().encodeSuccessEnvelope(null));

    Future<void> checkBanner(List<Finder> controls) async {
      for (final size in [const Size(568, 320), const Size(360, 740)]) {
        t.view.physicalSize = size;
        await t.pumpAndSettle();
        final banner = t.getRect(find.byType(BannerAdWidget));
        expect(
            find.descendant(
                of: find.byType(BannerAdWidget), matching: find.byType(Text)),
            findsNothing);
        expect(banner.bottom, size.height);
        expect(banner.height, greaterThanOrEqualTo(50));
        for (final control in controls) {
          final rect = t.getRect(control);
          expect(rect.height, greaterThan(0));
          expect(rect.bottom, lessThanOrEqualTo(banner.top));
          expect(rect.top, greaterThanOrEqualTo(0));
        }
      }
    }

    SharedPreferences.setMockInitialValues({});
    final progress = JourneyProgress();
    await progress.load();
    SoundService.instance.enabled = false;
    addTearDown(() => SoundService.instance.enabled = true);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    t.view.physicalSize = const Size(360, 740);
    await t.pumpWidget(MaterialApp(home: JourneyMap(progress: progress)));
    await t.pumpAndSettle();
    expect(find.text('CHAPTER 1 OF 10'), findsOneWidget);
    await checkBanner([find.widgetWithText(FilledButton, 'Play level 1')]);
    await t.tap(find.text('Play level 1'));
    await t.pumpAndSettle();
    expect(find.textContaining('Goal · Collect gold dots 0/'), findsOneWidget);
    await checkBanner([
      find.byType(GameBoard),
      find.byTooltip('Rotate left'),
      find.byTooltip('Rotate right')
    ]);
    for (final k in solutions.first) {
      final board = t.widget<GameBoard>(find.byType(GameBoard));
      final rect = t.getRect(find.byType(GameBoard));
      final side = rect.shortestSide;
      final size = board.engine.rows;
      final center = rect.center - Offset(side / 2, side / 2);
      await t.tapAt(center +
          Offset(
              (k % size + .5) * side / size, (k ~/ size + .5) * side / size));
      await t.pump(const Duration(milliseconds: 300));
      await t.pumpAndSettle();
    }
    expect(progress.total, 3);
    expect(find.text('Play level 2'), findsOneWidget);
    await t.tap(find.text('Level map'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Collection'));
    await t.pumpAndSettle();
    expect(find.text('Zen Origami · 1/10 folds'), findsOneWidget);
    await t.tap(find.text('Continue Journey'));
    await t.pumpAndSettle();
    expect(find.text('Play level 2'), findsOneWidget);
    await t.tap(find.byTooltip('Next chapter'));
    await t.pumpAndSettle();
    expect(find.text('Finish level 10 first'), findsOneWidget);
  });
  testWidgets(
      'Journey hints require a reward once per level, including retries',
      (t) async {
    t.binding.defaultBinaryMessenger.setMockMessageHandler(
        'plugins.flutter.io/google_mobile_ads',
        (m) async => const StandardMethodCodec().encodeSuccessEnvelope(null));
    SharedPreferences.setMockInitialValues({});
    SoundService.instance.enabled = false;
    addTearDown(() => SoundService.instance.enabled = true);
    final progress = JourneyProgress();
    await progress.load();
    var ads = 0;
    await t.pumpWidget(MaterialApp(
        home: JourneyPlay(
            number: 1,
            progress: progress,
            showRewardedAd: ({required onRewarded, onFailed}) {
              ads++;
              if (ads == 1) onFailed!();
              // Second ad closes without earning a reward.
              if (ads == 3) onRewarded();
            })));
    GameBoard board() => t.widget<GameBoard>(find.byType(GameBoard));
    Future<void> press(Finder target) async {
      await t.tap(target);
      await t.pumpAndSettle();
    }

    Future<void> request(String action) async {
      await press(find.byTooltip('Unlock hints'));
      await press(find.text(action));
    }

    await request('Not now');
    expect(ads, 0);
    await request('Watch ad');
    expect(find.text('Ad not ready, try again soon'), findsOneWidget);
    expect(board().highlightedCells, isEmpty);
    await request('Watch ad');
    expect(board().highlightedCells, isEmpty);
    await request('Watch ad');
    expect(board().highlightedCells, isNotEmpty);
    await press(find.byTooltip('Show a large match'));
    expect(ads, 3);
    await press(find.byTooltip('Restart level'));
    await press(find.byTooltip('Show a large match'));
    expect(board().highlightedCells, isNotEmpty);
    expect(ads, 3);
    for (final k in solutions.first) {
      board().onCellTap(k ~/ 7, k % 7);
      await t.pump(const Duration(milliseconds: 300));
      await t.pumpAndSettle();
    }
    await press(find.text('Play level 2'));
    expect(find.byTooltip('Unlock hints'), findsOneWidget);
    expect(board().highlightedCells, isEmpty);

    await t.pumpWidget(const SizedBox.shrink());
    final restored = JourneyProgress();
    await restored.load();
    expect(restored.hintsUnlocked(2), isFalse);
    await t.pumpWidget(MaterialApp(
        home: JourneyPlay(
            number: 1,
            progress: restored,
            showRewardedAd: ({required onRewarded, onFailed}) =>
                fail('Already rewarded'))));
    await t.pumpAndSettle();
    await press(find.byTooltip('Show a large match'));
    expect(board().highlightedCells, isNotEmpty);
  });
}
