import '../widgets/board_picker.dart';
// lib/screens/settings_screen.dart
import 'package:flutter/material.dart';
import '../widgets/paper.dart';
import '../services/sound_service.dart';
import '../models/game_models.dart';
import 'package:flutter/services.dart';

class SettingsScreen extends StatefulWidget {
  final GameSettings settings;
  final Function(GameSettings) onSave;
  final VoidCallback onBack;

  const SettingsScreen({
    super.key,
    required this.settings,
    required this.onSave,
    required this.onBack,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late GameSettings _local;

  @override
  void initState() {
    super.initState();
    _local = widget.settings.copyWith();
  }

  Widget _choice<T>(
          String label, T current, List<T> choices, ValueChanged<T> change) =>
      Row(children: [
        Expanded(child: Text(label)),
        DropdownButton<T>(
            value: current,
            items: [
              for (final item in choices)
                DropdownMenuItem(
                    value: item,
                    child: Text(item is BoardTemplate
                        ? '${item.name[0].toUpperCase()}${item.name.substring(1)}'
                        : '$item'))
            ],
            onChanged: (v) {
              if (v != null) setState(() => change(v));
            })
      ]);
  @override
  Widget build(BuildContext context) {
    final theme = _local.theme;
    final sizes =
        ({7, 9, 11, 13, 15, _local.rows, _local.cols}.toList()..sort());
    return AnnotatedRegion<SystemUiOverlayStyle>(
        value: theme.bars,
        child: Theme(
            data: theme.material,
            child: Scaffold(
                appBar: AppBar(
                    title: const Text('Settings'),
                    leading: BackButton(onPressed: widget.onBack)),
                bottomNavigationBar: SafeArea(
                    child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: FilledButton(
                            onPressed: () {
                              widget.onSave(_local);
                              widget.onBack();
                            },
                            child: const Text('Save & back')))),
                body: Center(
                    child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: ListView(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            children: [
                              const Text('Paper theme',
                                  style: TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.bold)),
                              for (final t in PaperTheme.values)
                                ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: SizedBox(
                                        width: 88, child: PaperScene(t)),
                                    title: Text(t.label),
                                    selected: t == theme,
                                    trailing: Icon(t == theme
                                        ? Icons.check_circle
                                        : Icons.circle_outlined),
                                    onTap: () =>
                                        setState(() => _local.theme = t)),
                              const Divider(),
                              _choice('Rows', _local.rows, sizes,
                                  (v) => _local.rows = v),
                              _choice('Columns', _local.cols, sizes,
                                  (v) => _local.cols = v),
                              BoardPicker(_local.template,
                                  (v) => setState(() => _local.template = v)),
                              _choice('Min group', _local.minGroupSize,
                                  [2, 3, 4, 5], (v) => _local.minGroupSize = v),
                              SwitchListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: const Text('Sound'),
                                  value: _local.soundEnabled,
                                  onChanged: (v) {
                                    setState(() => _local.soundEnabled = v);
                                    if (v) {
                                      final sound = SoundService.instance;
                                      final previous = sound.enabled;
                                      sound.enabled = true;
                                      sound.play(Sfx.pop);
                                      sound.enabled = previous;
                                    }
                                  }),
                              const Divider(),
                              const Text('How to play',
                                  style: TextStyle(fontSize: 21)),
                              const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 12),
                                  child: Text(
                                      'Tap matching pieces touching in any of eight directions, including diagonals. Min group sets how many you need. Rotate to change gravity. Collect all gold dots or clear the board to win. The round ends when no moves remain.'))
                            ]))))));
  }
}
