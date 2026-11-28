/// Pfennig Fuchser's mood, from the user's recent verdicts.
///
/// Ordered from worst to best. There is deliberately no "angry" state: he
/// criticizes purchases, never the person.
enum Mood { despairing, grumpy, neutral, content, proud }

/// How many of the newest verdicts count towards the mood.
const moodWindow = 10;

/// The mood that matches a single [verdict] (−2..+2), for showing one
/// expense on its own: −2 despairing … +2 proud. Values outside the range
/// are clamped, so a bad value from the server can't crash the sheet.
Mood moodForVerdict(int verdict) => Mood.values[verdict.clamp(-2, 2) + 2];

/// The mood for [verdicts], which must be ordered newest first.
///
/// Only the first [moodWindow] entries count. No verdicts at all gives
/// [Mood.neutral]. The thresholds are on the average `a = sum / n`:
/// `a ≤ -1.2` despairing, `a < -0.4` grumpy, `a ≤ 0.4` neutral,
/// `a < 1.2` content, otherwise proud.
///
/// Compared in integers: `sum / n ≤ -1.2` is the same as
/// `5 · sum ≤ -6 · n` (n is positive). With doubles, `-6 / 5` is not exactly
/// representable and a sum that hits a boundary could land on either side.
Mood moodFromVerdicts(List<int> verdicts) {
  final recent = verdicts.take(moodWindow).toList();
  if (recent.isEmpty) return Mood.neutral;

  final n = recent.length;
  final scaledSum = 5 * recent.fold<int>(0, (sum, v) => sum + v);

  if (scaledSum <= -6 * n) return Mood.despairing;
  if (scaledSum < -2 * n) return Mood.grumpy;
  if (scaledSum <= 2 * n) return Mood.neutral;
  if (scaledSum < 6 * n) return Mood.content;
  return Mood.proud;
}
