import 'package:flutter/material.dart';

import '../models/mood.dart';

/// Width and height of every hamster image in image pixels (the native
/// pixel-art grid). All five files share this canvas.
const hamsterGrid = 100;

/// The image for each mood. Swapping the art only means replacing these
/// files in `assets/hamster/`.
const hamsterAssets = <Mood, String>{
  Mood.despairing: 'assets/hamster/hamster_m2.png',
  Mood.grumpy: 'assets/hamster/hamster_m1.png',
  Mood.neutral: 'assets/hamster/hamster_0.png',
  Mood.content: 'assets/hamster/hamster_p1.png',
  Mood.proud: 'assets/hamster/hamster_p2.png',
};

/// Short label for [mood], shown next to the avatar and read by screen
/// readers.
String moodLabel(Mood mood) => switch (mood) {
  Mood.despairing => 'Despairing',
  Mood.grumpy => 'Grumpy',
  Mood.neutral => 'Neutral',
  Mood.content => 'Content',
  Mood.proud => 'Proud',
};

/// Pfennig Fuchser in [mood].
///
/// Pixel art must not be smoothed: [FilterQuality.none] scales by repeating
/// pixels, and the side length is snapped down to a whole multiple of
/// [hamsterGrid] so every image pixel becomes an equal square block.
/// Never use it without a visible text label next to it; the [Semantics]
/// label covers screen readers only.
class HamsterAvatar extends StatelessWidget {
  const HamsterAvatar({super.key, required this.mood, this.size = 100});

  final Mood mood;

  /// Requested side length in logical pixels; the rendered size is
  /// [snappedSize].
  final double size;

  /// [size] rounded down to a multiple of [hamsterGrid], at least one grid.
  double get snappedSize {
    final factor = size ~/ hamsterGrid;
    return (factor < 1 ? 1 : factor) * hamsterGrid.toDouble();
  }

  @override
  Widget build(BuildContext context) {
    final side = snappedSize;
    return Semantics(
      image: true,
      label: 'Pfennig Fuchser, ${moodLabel(mood).toLowerCase()}',
      child: Image.asset(
        hamsterAssets[mood]!,
        width: side,
        height: side,
        filterQuality: FilterQuality.none,
        excludeFromSemantics: true,
      ),
    );
  }
}
