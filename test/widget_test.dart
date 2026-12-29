import 'package:eight_neighbors/game/game_engine.dart';
import 'package:eight_neighbors/models/game_models.dart';
import 'package:eight_neighbors/screens/settings_screen.dart';
import 'package:eight_neighbors/widgets/game_board.dart';
import 'package:eight_neighbors/widgets/paper.dart';
import 'package:eight_neighbors/widgets/shape_painter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('hint reward survives a retry but expires on the next level', () {
    final engine = GameEngine(seed: 1);
    void start({bool retry = false}) => engine.newBoard(
          rows: 9,
          cols: 9,
          template: BoardTemplate.rectangle,
          minGroupSize: 2,
          retrySameLevel: retry,
        );

    start();
    expect(engine.hintsUnlocked, isFalse);
    engine.hintsUnlocked = true;
    engine.showHint(() {});
    engine.showHint(() {});
    expect(engine.hintsUnlocked, isTrue);
    start(retry: true);
    expect(engine.hintsUnlocked, isTrue);
    start();
    expect(engine.hintsUnlocked, isFalse);
  });

  testWidgets('Zen default, preview then save preserves board settings',
      (tester) async {
    final settings = GameSettings(template: BoardTemplate.diamond);
    expect(settings.theme, PaperTheme.zen);
    GameSettings? saved;
    await tester.pumpWidget(MaterialApp(
        home: SettingsScreen(
            settings: settings, onSave: (s) => saved = s, onBack: () {})));
    for (final theme in PaperTheme.values) {
      await tester.tap(find.text(theme.label));
      await tester.pumpAndSettle();
      expect(
          tester
              .widget<ListTile>(find.widgetWithText(ListTile, theme.label))
              .selected,
          isTrue);
    }
    expect(settings.theme, PaperTheme.zen);
    await tester.tap(find.text('Save & back'));
    expect(saved!.copyWith(rows: 15).theme, PaperTheme.midnight);
    expect(saved!.template, BoardTemplate.diamond);
  });
  for (final theme in PaperTheme.values) {
    testWidgets('${theme.label} fits all 15x15 layouts on a narrow phone',
        (tester) async {
      final engine = GameEngine();
      expect(ShapeType.values.map((t) => t.ink(theme.dark)).toSet().length, 6);
      for (final template in BoardTemplate.values) {
        engine.newBoard(
            rows: 15, cols: 15, template: template, minGroupSize: 2);
        await tester.pumpWidget(MaterialApp(
            theme: theme.material,
            home: Center(
                child: SizedBox(
                    width: 308,
                    height: 320,
                    child: GameBoard(
                        engine: engine,
                        onCellTap: (_, __) {},
                        onSwipeLeft: () {},
                        onSwipeRight: () {},
                        highlightedCells: const {},
                        poppingCells: const {})))));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final pieces = find.byWidgetPredicate(
            (w) => w is CustomPaint && w.painter is ShapePainter);
        expect(
            pieces,
            findsNWidgets(engine.board
                .expand((row) => row)
                .where((cell) => cell.isActive)
                .length));
        for (final w in tester.widgetList<CustomPaint>(pieces)) {
          expect((w.painter as ShapePainter).dark, theme.dark);
        }
      }
    });
  }
}
