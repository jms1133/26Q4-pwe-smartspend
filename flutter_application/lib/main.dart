import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:openapi/api.dart';

import 'app_services.dart';
import 'providers/auth_provider.dart';
import 'providers/expense_provider.dart';
import 'screens/analytics_screen.dart';
import 'screens/auth_gate.dart';
import 'services/api_errors.dart';
import 'services/token_store.dart';
import 'theme/hamster_palette.dart';
import 'widgets/mood_card.dart';

const _serverUrl = 'http://localhost:8082';

void main() {
  final services = AppServices.create(
    basePath: _serverUrl,
    store: SharedPreferencesTokenStore(),
  );
  services.auth.restore();
  runApp(SmartSpendApp(services: services));
}

class SmartSpendApp extends StatelessWidget {
  const SmartSpendApp({super.key, required this.services});

  final AppServices services;

  @override
  Widget build(BuildContext context) {
    // `.value` because the objects are created in main(), not by the
    // provider; the provider then also doesn't dispose them.
    return MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: services.apiClient),
        ChangeNotifierProvider<AuthProvider>.value(value: services.auth),
        ChangeNotifierProvider<ExpenseProvider>.value(
          value: services.expenses,
        ),
      ],
      child: MaterialApp(
        navigatorKey: services.navigatorKey,
        title: 'Smart Spend',
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: hamsterOrange),
          useMaterial3: true,
        ),
        home: AuthGate(signedIn: (_) => const DashboardScreen()),
      ),
    );
  }
}

/// Stateful only for [initState]: the first load runs once when the
/// dashboard is inserted into the tree, i.e. right after login or after a
/// restored session, when a token exists.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  @override
  void initState() {
    super.initState();
    // initState runs during the build phase, where notifyListeners() is not
    // allowed; the microtask starts the load right after this frame.
    final provider = context.read<ExpenseProvider>();
    Future.microtask(() {
      provider.loadExpenses();
      provider.loadCategories();
    });
  }

  @override
  Widget build(BuildContext context) {
    final username = context.select<AuthProvider, String?>((a) => a.username);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Smart Spend'),
        actions: [
          if (username != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(username, key: const Key('appbar-username')),
              ),
            ),
          IconButton(
            tooltip: 'Analytics',
            icon: const Icon(Icons.insights),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const AnalyticsScreen(),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: () =>
                context.read<ExpenseProvider>().loadExpenses(),
          ),
          IconButton(
            key: const Key('logout-button'),
            tooltip: 'Log out',
            icon: const Icon(Icons.logout),
            onPressed: () => context.read<AuthProvider>().logout(),
          ),
        ],
      ),
      body: Consumer<ExpenseProvider>(
        builder: (context, provider, _) {
          if (provider.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (provider.error != null) {
            return _ErrorView(
              message: provider.error!,
              onRetry: provider.loadExpenses,
            );
          }

          // `mood` and `latestVerdictComment` are computed from the list;
          // the Consumer rebuilds on every notifyListeners(), so the card
          // follows each add, edit and delete.
          final moodCard = MoodCard(
            mood: provider.mood,
            comment: provider.latestVerdictComment,
          );

          if (provider.expenses.isEmpty) {
            return Column(
              children: [
                moodCard,
                const Expanded(
                  child: Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        emptyDashboardLine,
                        key: Key('empty-dashboard'),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ),
              ],
            );
          }

          return RefreshIndicator(
            onRefresh: provider.loadExpenses,
            child: Column(
              children: [
                moodCard,
                _TotalBanner(total: provider.total),
                Expanded(
                  child: ListView.separated(
                    itemCount: provider.expenses.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final expense = provider.expenses[index];
                      return _ExpenseTile(expense: expense);
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openForm(context),
        child: const Icon(Icons.add),
      ),
    );
  }

  Future<void> _openForm(BuildContext context, {Expense? existing}) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ExpenseFormScreen(existing: existing),
      ),
    );
  }
}

class _TotalBanner extends StatelessWidget {
  const _TotalBanner({required this.total});

  final double total;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      color: Theme.of(context).colorScheme.primaryContainer,
      child: Text(
        'Total: ${total.toStringAsFixed(2)} €',
        style: Theme.of(context).textTheme.titleLarge,
      ),
    );
  }
}

class _ExpenseTile extends StatelessWidget {
  const _ExpenseTile({required this.expense});

  final Expense expense;

  @override
  Widget build(BuildContext context) {
    final provider = context.read<ExpenseProvider>();
    return ListTile(
      title: Text(expense.title),
      subtitle: Text(
        expense.subcategory == null || expense.subcategory!.isEmpty
            ? expense.category
            : '${expense.category} · ${expense.subcategory}',
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${expense.amount.toStringAsFixed(2)} €',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          IconButton(
            tooltip: 'Edit',
            icon: const Icon(Icons.edit, size: 20),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => ExpenseFormScreen(existing: expense),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Delete',
            icon: const Icon(Icons.delete_outline, size: 20),
            onPressed: () => provider.removeExpense(expense.id),
          ),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: onRetry,
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryDropdown extends StatelessWidget {
  const _CategoryDropdown({
    required this.value,
    required this.isNew,
    required this.onChanged,
  });

  final String value;
  final bool isNew;
  final void Function(String value, bool isNew) onChanged;

  static const String _addNewSentinel = '__add_new__';

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ExpenseProvider>();
    final names = provider.categoryNames;

    final options = <String>[...names];
    if (isNew && !options.contains(value)) {
      options.insert(0, value);
    }
    if (!options.contains(value)) {
      options.add(value);
    }

    return DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Category',
        border: OutlineInputBorder(),
      ),
      items: [
        for (final name in options)
          DropdownMenuItem(
            value: name,
            child: Text(
              (isNew && name == value) ? '$name (new)' : name,
            ),
          ),
        const DropdownMenuItem(
          value: _addNewSentinel,
          child: Text('+ Add new category…'),
        ),
      ],
      onChanged: (selected) async {
        if (selected == null) return;
        if (selected == _addNewSentinel) {
          final created = await _promptNewCategory(context);
          if (created != null && created.isNotEmpty) {
            final known = provider.categoryNames;
            final existed =
                known.any((n) => n.toLowerCase() == created.toLowerCase());
            onChanged(created, !existed);
          }
          return;
        }
        onChanged(selected, false);
      },
    );
  }

  Future<String?> _promptNewCategory(BuildContext context) {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('New category'),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Category name',
              border: OutlineInputBorder(),
            ),
            onSubmitted: (value) =>
                Navigator.of(dialogContext).pop(value.trim()),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.of(dialogContext).pop(controller.text.trim()),
              child: const Text('Add'),
            ),
          ],
        );
      },
    );
  }
}

class ExpenseFormScreen extends StatefulWidget {
  const ExpenseFormScreen({super.key, this.existing});

  final Expense? existing;

  @override
  State<ExpenseFormScreen> createState() => _ExpenseFormScreenState();
}

class _ExpenseFormScreenState extends State<ExpenseFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _amountController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _subcategoryController;
  final _nlController = TextEditingController();
  String _category = 'other';
  bool _categoryIsNew = false;
  bool _submitting = false;
  bool _classifying = false;

  /// Pfennig Fuchser's verdict, not shown in the form. On edit it starts as
  /// the stored one, because PUT replaces the whole expense and a missing
  /// verdict would clear it; a new parse replaces it. Manual entry keeps it
  /// null. Editing amount or category by hand does not change it (known
  /// limitation, see the Step 9 brief).
  int? _verdict;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _titleController = TextEditingController(text: existing?.title ?? '');
    _amountController = TextEditingController(
      text: existing != null ? existing.amount.toString() : '',
    );
    _descriptionController =
        TextEditingController(text: existing?.description ?? '');
    _subcategoryController =
        TextEditingController(text: existing?.subcategory ?? '');
    _category = existing?.category ?? 'other';
    _verdict = existing?.verdict;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    _descriptionController.dispose();
    _subcategoryController.dispose();
    _nlController.dispose();
    super.dispose();
  }

  Future<void> _classify() async {
    final text = _nlController.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Type what you spent first.')),
      );
      return;
    }

    setState(() => _classifying = true);

    final api = DefaultApi(context.read<ApiClient>());
    try {
      final parsed = await api.classifyText(ClassifyInput(text: text));
      if (!mounted) return;
      if (parsed == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not parse that expense.')),
        );
        return;
      }
      final known = context.read<ExpenseProvider>().categoryNames;
      setState(() {
        _titleController.text = parsed.title;
        _amountController.text = parsed.amount.toString();
        _subcategoryController.text = parsed.subcategory ?? '';
        _descriptionController.text = parsed.description ?? '';
        _category = parsed.category;
        _verdict = parsed.verdict;
        _categoryIsNew = !known
            .any((name) => name.toLowerCase() == parsed.category.toLowerCase());
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Review the fields, then add.')),
      );
    } catch (e) {
      if (!mounted) return;
      if (isUnauthorized(e)) {
        // Ends the session; onSessionEnded closes this form.
        context.read<AuthProvider>().logout(sessionExpired: true);
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(describeApiError(e, 'AI parsing failed'))),
      );
    } finally {
      if (mounted) setState(() => _classifying = false);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _submitting = true);

    final description = _descriptionController.text.trim();
    final subcategory = _subcategoryController.text.trim();
    final input = ExpenseInput(
      title: _titleController.text.trim(),
      category: _category,
      amount: double.parse(_amountController.text.trim().replaceAll(',', '.')),
      description: description.isEmpty ? null : description,
      subcategory: subcategory.isEmpty ? null : subcategory,
      verdict: _verdict,
    );

    final provider = context.read<ExpenseProvider>();
    final success = _isEditing
        ? await provider.editExpense(widget.existing!.id, input)
        : await provider.addExpense(input);

    if (!mounted) return;
    // A 401 already ended the session and closed this form.
    if (!context.read<AuthProvider>().isAuthenticated) return;

    if (success) {
      Navigator.of(context).pop();
    } else {
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(provider.error ?? 'Something went wrong')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Expense' : 'New Expense'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              if (!_isEditing) ...[
                TextField(
                  controller: _nlController,
                  decoration: const InputDecoration(
                    labelText: 'Describe your expense',
                    hintText: 'e.g. I spent 15 euros on cinema tickets',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.auto_awesome),
                  ),
                  onSubmitted: (_) => _classifying ? null : _classify(),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _classifying ? null : _classify,
                  icon: _classifying
                      ? const SizedBox(
                          height: 16,
                          width: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.auto_awesome),
                  label: Text(_classifying ? 'Parsing…' : 'Parse with AI'),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Divider(),
                ),
              ],
              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'Title',
                  border: OutlineInputBorder(),
                ),
                validator: (value) =>
                    (value == null || value.trim().isEmpty)
                        ? 'Title is required'
                        : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _amountController,
                decoration: const InputDecoration(
                  labelText: 'Amount (€)',
                  border: OutlineInputBorder(),
                ),
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Amount is required';
                  }
                  final parsed =
                      double.tryParse(value.trim().replaceAll(',', '.'));
                  if (parsed == null) return 'Enter a valid number';
                  if (parsed <= 0) return 'Amount must be positive';
                  return null;
                },
              ),
              const SizedBox(height: 16),
              _CategoryDropdown(
                value: _category,
                isNew: _categoryIsNew,
                onChanged: (value, isNew) {
                  setState(() {
                    _category = value;
                    _categoryIsNew = isNew;
                  });
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _descriptionController,
                decoration: const InputDecoration(
                  labelText: 'KI-Kommentar (optional)',
                  helperText: 'Vom KI-Finanzberater — frei editierbar',
                  prefixIcon: Icon(Icons.chat_bubble_outline),
                  border: OutlineInputBorder(),
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _subcategoryController,
                decoration: const InputDecoration(
                  labelText: 'Subcategory (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _submitting ? null : _submit,
                child: _submitting
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(_isEditing ? 'Save Changes' : 'Add Expense'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
