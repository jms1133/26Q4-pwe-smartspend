import 'package:flutter/material.dart';

import '../models/mood.dart';

/// Pfennig Fuchser's fur, sampled from `hamster_0.png`. Seed of the app theme.
const hamsterOrange = Color(0xFFF6B237);

/// One palette seed per mood, taken from his outfit. There is no red on
/// purpose: the scale never reads as "angry".
const moodSeeds = <Mood, Color>{
  Mood.despairing: Color(0xFF9E532C), // vest brown
  Mood.grumpy: Color(0xFFB8733A), // muted brown-orange
  Mood.neutral: hamsterOrange,
  Mood.content: Color(0xFF8A9A3B), // olive
  Mood.proud: Color(0xFF589E55), // visor green
};

final _schemes = <Mood, ColorScheme>{};

/// The light [ColorScheme] for [mood]. `fromSeed` computes a whole tonal
/// palette, so each scheme is built once and then reused.
ColorScheme moodScheme(Mood mood) => _schemes.putIfAbsent(
  mood,
  () => ColorScheme.fromSeed(seedColor: moodSeeds[mood]!),
);
