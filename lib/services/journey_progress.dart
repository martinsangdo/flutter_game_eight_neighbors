import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../game/levels.dart';

/// A contiguous list of best scores also defines the first unplayed level.
/// Replaying a level cannot award extra folds or downgrade a rating.
class JourneyProgress extends ChangeNotifier {
  static const key = 'journey.stars.v1';
  final List<int> _best = [];
  final _hintLevels = <int>{};
  String _hintKey(int number) => 'journey.hints.v1.$number';
  bool hintsUnlocked(int number) => _hintLevels.contains(number);

  Future<bool> unlockHints(int number) async {
    // Keep the earned reward in memory even if local storage fails.
    _hintLevels.add(number);
    try {
      final prefs = await SharedPreferences.getInstance();
      return await prefs.setBool(_hintKey(number), true);
    } catch (_) {
      return false;
    }
  }

  int get completed => _best.length;
  int get current => completed == levels.length ? completed : completed + 1;
  int get total => _best.fold(0, (a, b) => a + b);
  int stars(int number) => number <= completed ? _best[number - 1] : 0;
  int folds(int chapter) => (completed - chapter * 10).clamp(0, 10);
  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    for (final level in levels) {
      if (prefs.getBool(_hintKey(level.number)) == true) {
        _hintLevels.add(level.number);
      }
    }
    _best.clear();
    for (final value in prefs.getStringList(key) ?? <String>[]) {
      final n = int.tryParse(value);
      if (n == null || n < 1 || n > 3 || completed == levels.length) break;
      _best.add(n);
    }
    notifyListeners();
  }

  Future<bool> finish(int number, int rating) async {
    if (number < 1 || number > current || rating < 1 || rating > 3) {
      throw ArgumentError('Invalid journey result');
    }
    if (stars(number) >= rating) return true;
    final next = [..._best];
    if (number > completed) {
      next.add(rating);
    } else {
      next[number - 1] = rating;
    }
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setStringList(
        key, next.map((s) => s.toString()).toList())) {
      return false;
    }
    _best
      ..clear()
      ..addAll(next);
    notifyListeners();
    return true;
  }
}
