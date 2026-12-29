// lib/screens/game_screen.dart
import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../models/game_models.dart';
import '../game/game_engine.dart';
import '../widgets/game_board.dart';
import '../widgets/board_picker.dart';
import '../widgets/paper.dart';
import 'package:flutter/services.dart';
import '../widgets/banner_ad_widget.dart';
import '../services/ad_service.dart';
import '../services/sound_service.dart';

class GameScreen extends StatefulWidget {
  final GameSettings settings;
  final VoidCallback onExitToMenu;
  final Function(GameSettings) onUpdateSettings;

  const GameScreen({
    super.key,
    required this.settings,
    required this.onExitToMenu,
    required this.onUpdateSettings,
  });

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with TickerProviderStateMixin {
  final GameEngine _engine = GameEngine();

  Set<String> _highlighted = {};
  Set<String> _popping = {};
  bool _animating = false;

  // Toast
  String? _toastText;
  Timer? _toastTimer;

  // Overlay state
  bool _showGameOver = false;
  bool _showGameWin = false;
  bool _showAbandon = false;
  bool _showContinueOffer = false;
  bool _canContinue = true; // one continue per game

  ProgressionChoice? _progression;

  // Rotate animation
  late AnimationController _rotCtrl;
  late Animation<double> _rotAnim;
  bool _rotating = false;
  String _rotDir = 'right';

  // Score bump animation
  late AnimationController _scoreCtrl;
  late Animation<double> _scoreAnim;

  // Fireworks particles for win
  List<_Particle> _particles = [];
  Timer? _fireworksTimer;

  @override
  void initState() {
    super.initState();
    _rotCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 500));
    _rotAnim = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _rotCtrl, curve: Curves.easeInOut),
    );
    _rotCtrl.addStatusListener((s) {
      if (s == AnimationStatus.completed) {
        setState(() => _rotating = false);
        _animating = false;
      }
    });

    _scoreCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 300));
    _scoreAnim = Tween<double>(begin: 1, end: 1.5).animate(
      CurvedAnimation(parent: _scoreCtrl, curve: Curves.elasticOut),
    );

    _startNewGame();
  }

  @override
  void dispose() {
    _rotCtrl.dispose();
    _scoreCtrl.dispose();
    _toastTimer?.cancel();
    _fireworksTimer?.cancel();
    super.dispose();
  }

  void _startNewGame() {
    final s = widget.settings;
    _engine.newBoard(
      rows: s.rows,
      cols: s.cols,
      template: s.template,
      minGroupSize: s.minGroupSize,
    );
    setState(() {
      _highlighted = {};
      _popping = {};
      _showGameOver = false;
      _showGameWin = false;
      _showAbandon = false;
      _showContinueOffer = false;
      _canContinue = true;
      _progression = null;
    });
  }

  void _onCellTap(int row, int col) {
    if (_animating) return;
    final cell = _engine.board[row][col];
    if (!cell.hasShape) return;

    final connected = _engine.findConnectedShapes(row, col, cell.shapeType!);
    if (connected.length < _engine.minGroupSize) {
      SoundService.instance.play(Sfx.invalid);
      // Flash briefly to indicate invalid
      setState(() {
        _highlighted = {for (final p in connected) '${p[0]},${p[1]}'};
      });
      Future.delayed(const Duration(milliseconds: 250), () {
        if (mounted) setState(() => _highlighted = {});
      });
      return;
    }

    // Show highlight first
    setState(() {
      _highlighted = {for (final p in connected) '${p[0]},${p[1]}'};
    });

    Future.delayed(const Duration(milliseconds: 120), () {
      if (!mounted) return;
      SoundService.instance.play(Sfx.pop);
      // Pop animation
      setState(() {
        _popping = {for (final p in connected) '${p[0]},${p[1]}'};
        _highlighted = {};
      });

      Future.delayed(const Duration(milliseconds: 320), () {
        if (!mounted) return;
        final result = _engine.tapCell(row, col);
        setState(() {
          _popping = {};
          _highlighted = {};
        });

        _scoreCtrl.forward(from: 0);

        if (result.prizes > 0) {
          SoundService.instance.play(Sfx.prize);
          _showToast('⭐ Prize! +${result.prizes * 50} bonus');
        }

        // Check win / lose
        Future.delayed(const Duration(milliseconds: 100), () {
          if (!mounted) return;
          if (_engine.isBoardEmpty || _engine.allPrizesCollected) {
            _triggerWin();
          } else if (!_engine.hasValidMoves()) {
            _triggerGameOver();
          }
          setState(() {});
        });
      });
    });
  }

  void _rotateBoard(String dir) {
    if (_animating || _rotating) return;
    _rotating = true;
    _animating = true;
    _rotDir = dir;
    SoundService.instance.play(Sfx.rotate);
    setState(() => _highlighted = {});

    _rotCtrl.forward(from: 0).then((_) {
      _engine.rotateBoard(dir);
      _rotCtrl.reset();
      setState(() {
        _rotating = false;
        _animating = false;
      });
      if (!_engine.hasValidMoves() && !_engine.isBoardEmpty) {
        _triggerGameOver();
      }
    });
  }

  void _triggerWin() {
    SoundService.instance.play(Sfx.win);
    final bumped = _engine.bumpSize(_engine.rows, _engine.cols, 'larger');
    setState(() {
      _showGameWin = true;
      _progression = ProgressionChoice(
        rows: bumped['rows']!,
        cols: bumped['cols']!,
        template: widget.settings.template,
        startRows: _engine.rows,
        startCols: _engine.cols,
        which: 'win',
      );
    });
    _startFireworks();
  }

  void _triggerGameOver() {
    SoundService.instance.play(Sfx.gameOver);
    final bumped = _engine.bumpSize(_engine.rows, _engine.cols, 'smaller');
    final progression = ProgressionChoice(
      rows: bumped['rows']!,
      cols: bumped['cols']!,
      template: widget.settings.template,
      startRows: _engine.rows,
      startCols: _engine.cols,
      which: 'over',
    );
    if (_canContinue &&
        _engine.hasSnapshot &&
        AdService.instance.isRewardedAdReady) {
      setState(() {
        _showContinueOffer = true;
        _progression = progression;
      });
    } else {
      setState(() {
        _showGameOver = true;
        _progression = progression;
      });
    }
  }

  void _startFireworks() {
    final rng = Random();
    final particles = <_Particle>[];
    for (int i = 0; i < 60; i++) {
      particles.add(_Particle(
        x: rng.nextDouble(),
        y: rng.nextDouble() * 0.6,
        vx: (rng.nextDouble() - 0.5) * 0.012,
        vy: -rng.nextDouble() * 0.018 - 0.005,
        color: HSVColor.fromAHSV(1, rng.nextDouble() * 360, 1, 1).toColor(),
        size: 4 + rng.nextDouble() * 5,
      ));
    }
    setState(() => _particles = particles);

    _fireworksTimer = Timer.periodic(const Duration(milliseconds: 40), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() {
        for (final p in _particles) {
          p.x += p.vx;
          p.y += p.vy;
          p.vy += 0.001; // gravity
          p.life -= 0.02;
        }
        _particles.removeWhere((p) => p.life <= 0);
      });
      if (_particles.isEmpty) t.cancel();
    });
  }

  void _nextLevel() {
    if (_progression == null) return;
    final newSettings = widget.settings.copyWith(
      rows: _progression!.rows,
      cols: _progression!.cols,
      template: _progression!.template,
    );
    // Compare the original settings because rotation can swap the engine dimensions.
    final retrySameLevel = _showGameOver &&
        newSettings.rows == widget.settings.rows &&
        newSettings.cols == widget.settings.cols &&
        newSettings.template == widget.settings.template;
    widget.onUpdateSettings(newSettings);
    _engine.newBoard(
      retrySameLevel: retrySameLevel,
      rows: newSettings.rows,
      cols: newSettings.cols,
      template: newSettings.template,
      minGroupSize: newSettings.minGroupSize,
    );
    _fireworksTimer?.cancel();
    setState(() {
      _showGameWin = false;
      _showGameOver = false;
      _progression = null;
      _particles = [];
      _highlighted = {};
      _popping = {};
    });
  }

  void _showToast(String msg) {
    _toastTimer?.cancel();
    setState(() => _toastText = msg);
    _toastTimer = Timer(const Duration(milliseconds: 2500), () {
      if (mounted) setState(() => _toastText = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: widget.settings.theme.paper,
      bottomNavigationBar: const BannerAdWidget(),
      body: Stack(
        children: [
          // Board + rotation
          AnnotatedRegion<SystemUiOverlayStyle>(
              value: widget.settings.theme.bars,
              child: Theme(
                  data: widget.settings.theme.material,
                  child: SafeArea(child: LayoutBuilder(builder: (context, c) {
                    final compact = c.maxHeight < 440;
                    final spare = c.maxHeight - c.maxWidth - 116;
                    final footer = min(c.maxWidth / 3.04, max(0.0, spare - 64));
                    final board = AnimatedBuilder(
                      animation: _rotAnim,
                      builder: (_, child) {
                        final angle = _rotating
                            ? (_rotDir == 'right'
                                    ? _rotAnim.value
                                    : -_rotAnim.value) *
                                pi /
                                2
                            : 0.0;
                        return Transform.rotate(
                          angle: angle,
                          child: child,
                        );
                      },
                      child: GameBoard(
                        engine: _engine,
                        onCellTap: _onCellTap,
                        highlightedCells: _highlighted.isNotEmpty
                            ? _highlighted
                            : _engine.hintCells,
                        poppingCells: _popping,
                        onSwipeLeft: () => _rotateBoard('left'),
                        onSwipeRight: () => _rotateBoard('right'),
                      ),
                    );
                    if (compact && c.maxWidth >= 420) {
                      return Row(children: [
                        SizedBox(
                            width: 104,
                            child: SingleChildScrollView(
                                child: _hud(Axis.vertical))),
                        Expanded(child: board),
                        SizedBox(width: 104, child: _rotation(Axis.vertical))
                      ]);
                    }
                    return Column(children: [
                      _hud(Axis.horizontal),
                      _goal(),
                      Expanded(
                          child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 6),
                              child: board)),
                      _rotation(Axis.horizontal),
                      if (footer >= 64)
                        SizedBox(
                            height: footer,
                            child: PaperScene(widget.settings.theme)),
                    ]);
                  })))),

          // Fireworks
          if (_particles.isNotEmpty)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _FireworksPainter(_particles),
                ),
              ),
            ),

          // Toast
          if (_toastText != null)
            Positioned(
              bottom: 100,
              left: 0,
              right: 0,
              child: Center(
                child: AnimatedOpacity(
                  opacity: _toastText != null ? 1 : 0,
                  duration: const Duration(milliseconds: 300),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 22, vertical: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xF00F0F1E),
                      border: Border.all(color: const Color(0xFFFBBF24)),
                      borderRadius: BorderRadius.circular(30),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFFBBF24).withValues(alpha: 0.4),
                          blurRadius: 20,
                        )
                      ],
                    ),
                    child: Text(
                      _toastText!,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ),
            ),

          // Abandon confirm
          if (_showAbandon) _buildAbandonOverlay(),

          // Continue offer (rewarded ad)
          if (_showContinueOffer) _buildContinueOfferOverlay(),

          if (_showGameOver || _showGameWin) _resultOverlay(),
        ],
      ),
    );
  }

  Widget _goal() {
    final left = _engine.remainingPrizes;
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
      child: Column(children: [
        Text('Collect all gold dots · $left left',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: widget.settings.theme.accent)),
        Text('Tap ${_engine.minGroupSize}+ matching neighbors',
            textAlign: TextAlign.center),
      ]),
    );
  }

  Widget _hud(Axis direction) => Flex(
          direction: direction,
          mainAxisSize:
              direction == Axis.vertical ? MainAxisSize.min : MainAxisSize.max,
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            IconButton(
                tooltip: 'Menu',
                icon: const Icon(Icons.menu),
                onPressed: () {
                  if (_engine.hasMadeMove) {
                    setState(() => _showAbandon = true);
                  } else {
                    widget.onExitToMenu();
                  }
                }),
            ScaleTransition(
                scale: _scoreAnim,
                child: Text('${_engine.score}',
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Georgia',
                        fontFamilyFallback: const ['serif'],
                        fontSize: 26,
                        color: widget.settings.theme.ink))),
            if (direction == Axis.vertical) _goal(),
            IconButton(
                tooltip: 'Hint',
                icon: const Icon(Icons.lightbulb_outline),
                onPressed: _onHintTap),
          ]);

  void _onHintTap() {
    if (_animating || _showGameOver || _showGameWin) return;
    void revealHint() {
      _engine.showHint(() {
        if (mounted) setState(() {});
      });
    }

    if (_engine.hintsUnlocked) return revealHint();
    AdService.instance.showRewardedAd(
      onRewarded: () {
        if (!mounted) return;
        _engine.hintsUnlocked = true;
        revealHint();
      },
      onFailed: () {
        if (mounted) _showToast('Ad not ready, try again soon');
      },
    );
  }

  Widget _rotation(Axis direction) => Flex(
          direction: direction,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
                tooltip: 'Rotate left',
                icon: const Icon(Icons.rotate_left, size: 30),
                onPressed: _animating ? null : () => _rotateBoard('left')),
            const SizedBox(width: 52, height: 24),
            IconButton(
                tooltip: 'Rotate right',
                icon: const Icon(Icons.rotate_right, size: 30),
                onPressed: _animating ? null : () => _rotateBoard('right')),
          ]);

  Widget _buildContinueOfferOverlay() {
    return _Overlay(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('No moves left!',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          const Text('Watch a short video to continue?',
              style: TextStyle(color: Colors.white70, fontSize: 14),
              textAlign: TextAlign.center),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _OverlayButton(
                label: 'NO THANKS',
                color: const Color(0xFF6B7280),
                onTap: () {
                  setState(() {
                    _showContinueOffer = false;
                    _showGameOver = true;
                  });
                },
              ),
              _OverlayButton(
                label: '▶ CONTINUE',
                color: const Color(0xFF22C55E),
                onTap: () {
                  setState(() => _showContinueOffer = false);
                  AdService.instance.showRewardedAd(
                    onRewarded: () {
                      _engine.restoreSnapshot();
                      setState(() {
                        _canContinue = false;
                        _showGameOver = false;
                      });
                    },
                    onFailed: () {
                      setState(() => _showGameOver = true);
                    },
                  );
                  _canContinue = false;
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAbandonOverlay() {
    return _Overlay(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Leave game?',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          const Text('Your progress will be lost.',
              style: TextStyle(color: Colors.white70, fontSize: 14)),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _OverlayButton(
                label: 'CANCEL',
                color: const Color(0xFF3B82F6),
                onTap: () => setState(() => _showAbandon = false),
              ),
              _OverlayButton(
                label: 'LEAVE',
                color: const Color(0xFFEF4444),
                onTap: widget.onExitToMenu,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _resultOverlay() {
    final p = _progression!;
    final theme = widget.settings.theme;
    void resize(String direction) {
      final size = _engine.bumpSize(p.rows, p.cols, direction);
      setState(() => _progression = p.withSize(size['rows']!, size['cols']!));
    }

    return Positioned.fill(
        child: Theme(
            data: theme.material,
            child: Stack(children: [
              const ModalBarrier(dismissible: false, color: Colors.black54),
              Center(
                  child: Dialog(
                insetPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                constraints: const BoxConstraints(maxWidth: 392),
                backgroundColor: theme.paper,
                child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Flexible(
                          child: SingleChildScrollView(
                              child: Column(children: [
                        Icon(
                            _showGameWin
                                ? Icons.emoji_events_rounded
                                : Icons.replay_rounded,
                            size: 44,
                            color: _showGameWin
                                ? const Color(0xffdb9214)
                                : theme.accent),
                        Text(_showGameWin ? 'You win!' : 'Game over',
                            style: TextStyle(
                                color: theme.ink,
                                fontWeight: FontWeight.bold,
                                fontSize: 30)),
                        Text('Score · ${_engine.score}',
                            style: TextStyle(
                                color: theme.accent,
                                fontSize: 18,
                                fontWeight: FontWeight.bold)),
                        const Divider(height: 28),
                        BoardPicker(
                            p.template,
                            (shape) => setState(
                                () => _progression = p.withTemplate(shape))),
                        const SizedBox(height: 16),
                        Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              IconButton.filledTonal(
                                  tooltip: 'Smaller board',
                                  icon: const Icon(Icons.remove),
                                  onPressed:
                                      _engine.canBump(p.rows, p.cols, 'smaller')
                                          ? () => resize('smaller')
                                          : null),
                              Flexible(
                                  child: Column(children: [
                                const Text('Board size',
                                    textAlign: TextAlign.center),
                                Text('${p.rows} × ${p.cols}',
                                    style: const TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold)),
                              ])),
                              IconButton.filledTonal(
                                  tooltip: 'Larger board',
                                  icon: const Icon(Icons.add),
                                  onPressed:
                                      _engine.canBump(p.rows, p.cols, 'larger')
                                          ? () => resize('larger')
                                          : null),
                            ]),
                      ]))),
                      const SizedBox(height: 16),
                      SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                  minimumSize: const Size(0, 52)),
                              onPressed: _nextLevel,
                              icon: Icon(_showGameWin
                                  ? Icons.play_arrow_rounded
                                  : Icons.refresh),
                              label: Text(
                                  _showGameWin ? 'Next level' : 'Try again',
                                  style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.bold)))),
                    ])),
              )),
            ])));
  }
}

// ── Overlay widget ────────────────────────────────────────────────────────────

class _Overlay extends StatelessWidget {
  final Widget child;

  const _Overlay({required this.child});

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Container(
        color: Colors.black54,
        child: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 360),
            margin: const EdgeInsets.symmetric(horizontal: 24),
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: const Color(0xE6000020),
              borderRadius: BorderRadius.circular(24),
              boxShadow: const [
                BoxShadow(color: Colors.black54, blurRadius: 30)
              ],
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _OverlayButton extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _OverlayButton(
      {required this.label, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.black, width: 2),
        ),
        child: Text(label,
            style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 14)),
      ),
    );
  }
}

class _Particle {
  double x, y, vx, vy, life = 1.0, size;
  Color color;
  _Particle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.color,
    required this.size,
  });
}

class _FireworksPainter extends CustomPainter {
  final List<_Particle> particles;
  _FireworksPainter(this.particles);

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in particles) {
      final paint = Paint()
        ..color = p.color.withValues(alpha: p.life.clamp(0, 1))
        ..style = PaintingStyle.fill;
      canvas.drawCircle(
          Offset(p.x * size.width, p.y * size.height), p.size, paint);
    }
  }

  @override
  bool shouldRepaint(_FireworksPainter old) => true;
}

// ── Extension helpers on ProgressionChoice ────────────────────────────────────

extension _ProgressionExt on ProgressionChoice {
  ProgressionChoice withSize(int r, int c) => ProgressionChoice(
        rows: r,
        cols: c,
        template: template,
        startRows: startRows,
        startCols: startCols,
        which: which,
      );
  ProgressionChoice withTemplate(BoardTemplate t) => ProgressionChoice(
        rows: rows,
        cols: cols,
        template: t,
        startRows: startRows,
        startCols: startCols,
        which: which,
      );
}
