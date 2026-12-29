import 'package:eight_neighbors/widgets/game_board.dart';
import 'package:eight_neighbors/services/sound_service.dart';
import 'package:eight_neighbors/main.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/services.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eight_neighbors/screens/game_screen.dart';
import 'package:eight_neighbors/models/game_models.dart';

void main() {
  testWidgets('Menu saves theme and gameplay fits portrait and landscape',
      (t) async {
    t.binding.defaultBinaryMessenger.setMockMessageHandler(
        'plugins.flutter.io/google_mobile_ads',
        (m) async => const StandardMethodCodec().encodeSuccessEnvelope(null));
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform_views,
        (call) async => call.method == "create"
            ? 1
            : call.method == "resize"
                ? call.arguments
                : null);
    t.view.devicePixelRatio = 1;

    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(390, 844);
    await t.pumpWidget(const EightNeighborsApp());
    await t.pumpAndSettle();
    expect(find.text('ZEN ORIGAMI'), findsOneWidget);
    expect(find.text('7 board shapes + Random'), findsOneWidget);
    expect(find.text('10 chapters · 100 levels'), findsOneWidget);
    await t.tap(find.text('Settings'));
    await t.pumpAndSettle();
    await t.tap(find.text('Midnight Origami'));
    await t.pumpAndSettle();
    await t.tap(find.text('Save & back'));
    await t.pumpAndSettle();
    expect(find.text('MIDNIGHT ORIGAMI'), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getString('paperTheme'),
        'midnight');
    await t.tap(find.text('Classic Mode'));
    await t.pumpAndSettle();
    expect(t.widget<GameScreen>(find.byType(GameScreen)).settings.theme,
        PaperTheme.midnight);
    SoundService.instance.enabled = false;
    addTearDown(() => SoundService.instance.enabled = true);
    final board = t.widget<GameBoard>(find.byType(GameBoard));
    for (final cell in board.engine.board.expand((row) => row)) {
      cell
        ..barrier = BarrierType.none
        ..shapeType = ShapeType.cube
        ..isActive = true;
    }
    expect(board.engine.minGroupSize, 3);
    expect(find.text('Tap 3+ matching neighbors'), findsOneWidget);
    expect(find.text('Collect all gold dots · 10 left'), findsOneWidget);
    board.onCellTap(0, 0);
    for (final ms in [120, 320, 100, 300]) {
      await t.pump(Duration(milliseconds: ms));
    }
    expect(find.text('You win!'), findsOneWidget);
    await t.tap(find.text('Triangle'));
    await t.pump();
    await t.tap(find.byTooltip('Smaller board'));
    await t.pump();
    t.view.physicalSize = const Size(568, 320);
    await t.pump();
    await t.tap(find.text('Next level'));
    await t.pumpAndSettle();
    expect(board.engine.template, BoardTemplate.triangle);
    expect(board.engine.rows, 9);
    expect(board.engine.cols, 9);
    for (final theme in PaperTheme.values) {
      final key = GlobalKey();
      t.view.physicalSize = const Size(360, 740);
      await t.pumpWidget(MaterialApp(
          theme: ThemeData.dark(),
          home: RepaintBoundary(
              key: key,
              child: GameScreen(
                  settings: GameSettings(
                      theme: theme,
                      rows: 15,
                      cols: 15,
                      template: [
                        BoardTemplate.rectangle,
                        BoardTemplate.diamond,
                        BoardTemplate.cross
                      ][theme.index]),
                  onExitToMenu: () {},
                  onUpdateSettings: (_) {}))));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      t.view.physicalSize = const Size(568, 320);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    }
  });
}
