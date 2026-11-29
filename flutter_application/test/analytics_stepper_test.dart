import 'package:flutter/material.dart';
import 'package:flutter_application_1/app_services.dart';
import 'package:flutter_application_1/providers/expense_provider.dart';
import 'package:flutter_application_1/screens/analytics_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/demo_seed_fixture.dart';
import 'support/fake_backend.dart';

/// The analytics month stepper on the presentation day (1 December) with
/// the real seed data: it starts on December, one tap back shows November
/// vs October, and it stops at October, the oldest month with data.
void main() {
  late FakeBackend backend;
  late AppServices services;

  setUp(() {
    backend = FakeBackend();
    services = AppServices.create(
      basePath: 'http://test',
      store: MemoryTokenStore(),
    );
    services.apiClient.client = backend.client;
  });

  /// Tall surface so the whole lazy ListView is built and on screen.
  Future<void> pumpAnalytics(WidgetTester tester, String username) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() => loadSeedUserInto(backend, services, username));
    await tester.pumpWidget(
      ChangeNotifierProvider<ExpenseProvider>.value(
        value: services.expenses,
        child: MaterialApp(home: AnalyticsScreen(now: seededAt)),
      ),
    );
    await tester.pumpAndSettle();
  }

  String textOf(WidgetTester tester, String key) =>
      tester.widget<Text>(find.byKey(Key(key))).data!;

  bool enabled(WidgetTester tester, String tooltip) =>
      tester
          .widget<IconButton>(
            find.ancestor(
              of: find.byTooltip(tooltip),
              matching: find.byType(IconButton),
            ),
          )
          .onPressed !=
      null;

  Future<void> tapPrevious(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Previous month'));
    await tester.pumpAndSettle();
  }

  /// Seed spend per category in one local month, in cents.
  Map<String, int> seedCents(String username, int month) {
    final cents = <String, int>{};
    for (final e in seedUsers[username]!) {
      if (seedTimestampOf(e).toLocal().month != month) continue;
      final amount = ((e['amount'] as num) * 100).round();
      cents.update(
        e['category'] as String,
        (v) => v + amount,
        ifAbsent: () => amount,
      );
    }
    return cents;
  }

  String signedEuro(int cents) =>
      '${cents < 0 ? '−' : '+'}${(cents.abs() / 100).toStringAsFixed(2)} €';

  testWidgets('starts on the current month with no expenses yet', (
    tester,
  ) async {
    await pumpAnalytics(tester, 'alice');

    expect(textOf(tester, 'stepper-month'), 'December 2026');
    expect(textOf(tester, 'comparison-headline'), 'No expenses yet this month');
    expect(enabled(tester, 'Next month'), isFalse);
    expect(enabled(tester, 'Previous month'), isTrue);
    expect(
      find.descendant(
        of: find.byKey(const Key('grid-month-total')),
        matching: find.text('0.00 €'),
      ),
      findsOneWidget,
    );
    expect(find.text('This month count'), findsOneWidget);
  });

  testWidgets('alice: one tap back shows November saving 50% vs October', (
    tester,
  ) async {
    await pumpAnalytics(tester, 'alice');
    await tapPrevious(tester);

    expect(textOf(tester, 'stepper-month'), 'November 2026');
    expect(
      textOf(tester, 'comparison-headline'),
      'You are saving 50% compared to October.',
    );
    expect(
      textOf(tester, 'comparison-totals'),
      'November 402.44 € · October 804.88 €',
    );
    expect(enabled(tester, 'Next month'), isTrue);
  });

  testWidgets('bob: one tap back shows November spending 157% more', (
    tester,
  ) async {
    await pumpAnalytics(tester, 'bob');
    await tapPrevious(tester);

    expect(
      textOf(tester, 'comparison-headline'),
      'You are spending 157% more than in October.',
    );
    expect(
      textOf(tester, 'comparison-totals'),
      'November 1103.28 € · October 429.29 €',
    );
  });

  testWidgets('the summary grid follows the selected month', (tester) async {
    await pumpAnalytics(tester, 'bob');
    await tapPrevious(tester);

    final november = seedUsers['bob']!
        .where((e) => seedTimestampOf(e).toLocal().month == 11)
        .length;
    expect(find.text('November 2026 count'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('grid-month-count')),
        matching: find.text('$november'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('grid-month-total')),
        matching: find.text('1103.28 €'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('per-category deltas cover both months, largest first', (
    tester,
  ) async {
    await pumpAnalytics(tester, 'alice');
    await tapPrevious(tester);

    final november = seedCents('alice', 11);
    final october = seedCents('alice', 10);
    final expected = {
      for (final c in {...november.keys, ...october.keys})
        c: (november[c] ?? 0) - (october[c] ?? 0),
    };
    for (final MapEntry(key: category, value: cents) in expected.entries) {
      expect(
        find.descendant(
          of: find.byKey(Key('delta-$category')),
          matching: find.text(signedEuro(cents)),
        ),
        findsOneWidget,
        reason: category,
      );
    }
    final rows = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('delta-'),
    );
    final shown = [
      for (final w in tester.widgetList(rows))
        (w.key! as ValueKey<String>).value.substring('delta-'.length),
    ];
    final magnitudes = [for (final c in shown) expected[c]!.abs()];

    expect(shown.toSet(), expected.keys.toSet());
    expect(
      magnitudes,
      [...magnitudes]..sort((a, b) => b.compareTo(a)),
      reason: 'rows sorted by absolute change, largest first: $shown',
    );
    expect(
      expected.values.any((c) => c < 0) && expected.values.any((c) => c > 0),
      isTrue,
      reason: 'the seed has both signs, so a signed sort would differ',
    );
  });

  testWidgets('stops at the oldest month, which has no previous data', (
    tester,
  ) async {
    await pumpAnalytics(tester, 'alice');
    await tapPrevious(tester);
    await tapPrevious(tester);

    expect(textOf(tester, 'stepper-month'), 'October 2026');
    expect(
      textOf(tester, 'comparison-headline'),
      'No data for the previous month',
    );
    expect(enabled(tester, 'Previous month'), isFalse);
    expect(find.textContaining('Per category vs'), findsNothing);
    expect(find.textContaining('Infinity'), findsNothing);

    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    expect(textOf(tester, 'stepper-month'), 'November 2026');
  });
}
