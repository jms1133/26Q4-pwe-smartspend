import 'package:flutter/material.dart';
import 'package:openapi/api.dart';
import 'package:provider/provider.dart';

import '../models/mood.dart';
import '../providers/auth_provider.dart';
import '../providers/expense_provider.dart';
import '../theme/hamster_palette.dart';
import '../util/date_format.dart';
import 'hamster_avatar.dart';

/// Opens the detail sheet for [expense].
///
/// A modal bottom sheet is its own route on the [Navigator], like a pushed
/// page: `Navigator.pop` closes it, and logout's `popUntil(isFirst)` closes
/// it too. [isScrollControlled] lets it grow past half the screen for a
/// long comment; the content scrolls when it is taller than the screen.
///
/// [onEdit] opens the form. It comes from the dashboard because the form
/// lives in `main.dart`, which this file must not import (cycle). The sheet
/// closes itself first, so the form opens on the dashboard, not on top of
/// a sheet that would show stale values after saving.
Future<void> showExpenseDetailSheet(
  BuildContext context, {
  required Expense expense,
  required VoidCallback onEdit,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 600),
    builder: (_) => ExpenseDetailSheet(expense: expense, onEdit: onEdit),
  );
}

/// All fields of one expense, Pfennig Fuchser's full comment and, when the
/// expense has a verdict, the hamster for that verdict with its label.
/// Edit and Delete live here; the dashboard tile only shows the amount.
class ExpenseDetailSheet extends StatelessWidget {
  const ExpenseDetailSheet({
    super.key,
    required this.expense,
    required this.onEdit,
  });

  final Expense expense;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final verdict = expense.verdict;
    final comment = expense.description?.trim();
    final hasComment = comment != null && comment.isNotEmpty;
    final subcategory = expense.subcategory?.trim();
    final categoryLine = (subcategory == null || subcategory.isEmpty)
        ? expense.category
        : '${expense.category} · $subcategory';

    return SingleChildScrollView(
      key: const Key('expense-detail-sheet'),
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            expense.title,
            key: const Key('detail-title'),
            style: textTheme.titleLarge,
          ),
          const SizedBox(height: 4),
          Text(
            '${expense.amount.toStringAsFixed(2)} €',
            key: const Key('detail-amount'),
            style: textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          _InfoRow(
            icon: Icons.schedule,
            text: formatDateTime(expense.timestamp),
            textKey: const Key('detail-date'),
          ),
          _InfoRow(
            icon: Icons.label_outline,
            text: categoryLine,
            textKey: const Key('detail-category'),
          ),
          const SizedBox(height: 16),
          if (verdict != null)
            _VerdictBlock(
              mood: moodForVerdict(verdict),
              comment: hasComment ? comment : null,
            )
          else if (hasComment)
            Text(
              comment,
              key: const Key('detail-comment'),
              style: textTheme.bodyMedium,
            ),
          const SizedBox(height: 24),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              Tooltip(
                message: 'Edit',
                child: FilledButton.tonalIcon(
                  onPressed: () {
                    Navigator.of(context).pop();
                    onEdit();
                  },
                  icon: const Icon(Icons.edit),
                  label: const Text('Edit'),
                ),
              ),
              Tooltip(
                message: 'Delete',
                child: OutlinedButton.icon(
                  onPressed: () => _confirmDelete(context),
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Delete'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Asks first, then deletes. On success the sheet closes; on failure it
  /// stays open with the error in a SnackBar. A 401 ends the session, and
  /// `onSessionEnded` closes the sheet with every other route.
  Future<void> _confirmDelete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete expense?'),
        content: Text('"${expense.title}" will be deleted.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('confirm-delete'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final provider = context.read<ExpenseProvider>();
    final success = await provider.removeExpense(expense.id);
    if (!context.mounted) return;
    if (!context.read<AuthProvider>().isAuthenticated) return;
    if (success) {
      Navigator.of(context).pop();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(provider.error ?? 'Something went wrong')),
      );
    }
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text, this.textKey});

  final IconData icon;
  final String text;
  final Key? textKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Icon(icon, size: 18, color: theme.colorScheme.outline),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, key: textKey, style: theme.textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}

/// The hamster for this one verdict, its label and the comment in a
/// bubble, in the mood's colours like the dashboard's mood card.
class _VerdictBlock extends StatelessWidget {
  const _VerdictBlock({required this.mood, this.comment});

  final Mood mood;
  final String? comment;

  @override
  Widget build(BuildContext context) {
    final scheme = moodScheme(mood);
    final textTheme = Theme.of(context).textTheme;
    return Container(
      key: const Key('detail-verdict'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          HamsterAvatar(mood: mood),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pfennig Fuchser',
                  style: textTheme.titleSmall?.copyWith(
                    color: scheme.onPrimaryContainer,
                  ),
                ),
                Text(
                  moodLabel(mood),
                  key: const Key('detail-mood-label'),
                  style: textTheme.labelLarge?.copyWith(
                    color: scheme.onPrimaryContainer,
                  ),
                ),
                if (comment != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: scheme.surface,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      comment!,
                      key: const Key('detail-comment'),
                      style: textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
