import 'package:flutter/material.dart';

import '../models/mood.dart';
import '../theme/hamster_palette.dart';
import 'hamster_avatar.dart';

/// His line when no expense has a comment yet.
const noCommentLine = 'Nothing to judge yet. My calculator is ready.';

/// His line on an empty dashboard.
const emptyDashboardLine =
    'Not a single cent spent yet. Tap + and I will count it. Twice.';

/// Pfennig Fuchser's card at the top of the dashboard: avatar, mood label
/// and a speech bubble with the newest verdict comment.
///
/// Takes plain values instead of reading the provider, so it can be tested
/// and reused without one. The colours come from the mood's own scheme;
/// [AnimatedContainer] fades between them when the mood changes, because
/// the widget is rebuilt with a new colour and animates towards it.
class MoodCard extends StatelessWidget {
  const MoodCard({super.key, required this.mood, this.comment});

  final Mood mood;

  /// The newest verdict comment; [noCommentLine] is shown when null or blank.
  final String? comment;

  @override
  Widget build(BuildContext context) {
    final scheme = moodScheme(mood);
    final textTheme = Theme.of(context).textTheme;
    final line = (comment == null || comment!.trim().isEmpty)
        ? noCommentLine
        : comment!;

    return AnimatedContainer(
      key: const Key('mood-card'),
      duration: const Duration(milliseconds: 400),
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      color: scheme.primaryContainer,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          HamsterAvatar(mood: mood),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pfennig Fuchser',
                  style: textTheme.titleMedium?.copyWith(
                    color: scheme.onPrimaryContainer,
                  ),
                ),
                Text(
                  moodLabel(mood),
                  key: const Key('mood-label'),
                  style: textTheme.labelLarge?.copyWith(
                    color: scheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    line,
                    key: const Key('mood-comment'),
                    style: textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
