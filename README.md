# Eight Neighbors

A casual puzzle game built with Flutter where you clear groups of matching shapes by tapping them.

## Origami Journey

Play 100 fixed puzzles in ten chapters. Each first completion reveals one more
section of the chapter illustration. The game saves completed levels and the
best star rating locally. Leaving an unfinished board restarts it on return.

- Tap a matching group of two or more, including diagonals. Gold dots are seals.
- Each rotation changes gravity and uses a separate rotation allowance.
- From level 7, each successful match costs one move. Invalid taps cost nothing.
- From level 16, a group marked with an equals sign needs a first tap to unfold.
- From level 21, clear a neighboring group to release a lock.
- Complete all displayed goals for one star. Finish within one move of the
  three-star target for two. Meet the target with a rotation left for three.

The fixed boards in `lib/game/levels.dart` are produced offline by
`dart run tool/build_journey.dart`. Run `flutter test` to replay the corresponding
solutions in `test/solutions.dart`. Regenerating replaces both files. Keep level
numbers stable because saved stars use campaign order.

## Classic Mode

- Tap any group of **2 or more adjacent matching shapes** to clear them. Shapes connect in all **8 directions** (including diagonals).
- Cleared shapes trigger **gravity** — remaining shapes fall down to fill the gaps.
- Larger groups score more points: **score = group size²**.
- Collect **prize tiles** hidden on the board for a **+50 bonus** each.
- The game ends when no valid moves remain.

## Features

- **8 board templates** — Rectangle, Diamond, Cross, Circle, Staircase, Corners, Triangle, Random
- **Dynamic board size** — from 7×7 up to 15×15, grows or shrinks between rounds
- **Hint system** — highlights the best available move for 3 seconds
- **Undo** — restore the board to the state before your last move (via rewarded ad)
- **Rotate board** — rotate the entire board left or right to open up new moves
- **AdMob integration** — banner and rewarded ads

## Tech Stack

- Flutter (Dart)
- `google_mobile_ads` for AdMob banner & rewarded ads
