import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_application_1/app_services.dart';
import 'package:flutter_application_1/main.dart';
import 'package:flutter_application_1/widgets/hamster_avatar.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/demo_seed_fixture.dart';
import 'support/fake_backend.dart';

/// The detail sheet, opened from a dashboard tile in the real app.
void main() {
  late FakeBackend backend;

  setUp(() {
    backend = FakeBackend()..users['alice'] = 'correct-horse';
  });

  Future<void> startLoggedIn(WidgetTester tester) async {
    final services = AppServices.create(
      basePath: 'http://test',
      store: MemoryTokenStore(),
    );
    services.apiClient.client = backend.client;
    unawaited(services.auth.restore());
    await tester.pumpWidget(SmartSpendApp(services: services));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('username-field')), 'alice');
    await tester.enterText(
      find.byKey(const Key('password-field')),
      'correct-horse',
    );
    await tester.tap(find.byKey(const Key('submit-button')));
    await tester.pumpAndSettle();
  }

  Future<void> openSheet(WidgetTester tester, String title) async {
    await tester.tap(find.text(title));
    await tester.pumpAndSettle();
  }

  String textOf(WidgetTester tester, String key) =>
      tester.widget<Text>(find.byKey(Key(key))).data!;

  /// Built from local time, so the expected text holds in every zone.
  final casinoTime = DateTime(2026, 10, 27, 19, 20).toUtc();

  void addCasino() => backend.addExpense(
    'alice',
    'Casino',
    200,
    verdict: -2,
    description: 'Zweihundert Euro.',
    timestamp: casinoTime,
    category: 'entertainment',
    subcategory: 'gambling',
  );

  testWidgets('the tile shows only the amount, no Edit or Delete', (
    tester,
  ) async {
    addCasino();
    await startLoggedIn(tester);

    expect(find.text('200.00 €'), findsOneWidget);
    expect(find.byTooltip('Edit'), findsNothing);
    expect(find.byTooltip('Delete'), findsNothing);
    expect(find.byKey(const Key('expense-detail-sheet')), findsNothing);
  });

  testWidgets('tapping a tile shows all fields, the hamster and its label', (
    tester,
  ) async {
    addCasino();
    await startLoggedIn(tester);
    await openSheet(tester, 'Casino');

    final sheet = find.byKey(const Key('expense-detail-sheet'));
    expect(sheet, findsOneWidget);
    expect(textOf(tester, 'detail-title'), 'Casino');
    expect(textOf(tester, 'detail-amount'), '200.00 €');
    expect(textOf(tester, 'detail-date'), '27 October 2026, 19:20');
    expect(textOf(tester, 'detail-category'), 'entertainment · gambling');
    expect(textOf(tester, 'detail-comment'), 'Zweihundert Euro.');
    expect(textOf(tester, 'detail-mood-label'), 'Despairing');

    final avatar = tester.widget<HamsterAvatar>(
      find.descendant(of: sheet, matching: find.byType(HamsterAvatar)),
    );
    expect(avatar.snappedSize, 100);
    expect(
      find.descendant(
        of: sheet,
        matching: find.bySemanticsLabel('Pfennig Fuchser, despairing'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('without a verdict: no hamster, no label, plain comment', (
    tester,
  ) async {
    backend.addExpense(
      'alice',
      'Manual entry',
      10,
      description: 'Typed by hand.',
    );
    await startLoggedIn(tester);
    await openSheet(tester, 'Manual entry');

    final sheet = find.byKey(const Key('expense-detail-sheet'));
    expect(
      find.descendant(of: sheet, matching: find.byType(HamsterAvatar)),
      findsNothing,
    );
    expect(find.byKey(const Key('detail-verdict')), findsNothing);
    expect(find.byKey(const Key('detail-mood-label')), findsNothing);
    expect(textOf(tester, 'detail-comment'), 'Typed by hand.');
    expect(textOf(tester, 'detail-category'), 'food');
  });

  testWidgets('Edit closes the sheet and opens the form for the expense', (
    tester,
  ) async {
    addCasino();
    await startLoggedIn(tester);
    await openSheet(tester, 'Casino');

    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('expense-detail-sheet')), findsNothing);
    expect(find.text('Save Changes'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Casino'), findsOneWidget);
  });

  testWidgets('Delete asks first; Cancel keeps the expense', (tester) async {
    addCasino();
    await startLoggedIn(tester);
    await openSheet(tester, 'Casino');

    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete expense?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('Delete expense?'), findsNothing);
    expect(find.byKey(const Key('expense-detail-sheet')), findsOneWidget);
    expect(backend.expensesOf('alice'), hasLength(1));
    expect(backend.requests.where((r) => r.method == 'DELETE'), isEmpty);
  });

  testWidgets('Delete after confirmation removes it and closes the sheet', (
    tester,
  ) async {
    addCasino();
    await startLoggedIn(tester);
    await openSheet(tester, 'Casino');

    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-delete')));
    await tester.pumpAndSettle();

    expect(backend.expensesOf('alice'), isEmpty);
    expect(find.byKey(const Key('expense-detail-sheet')), findsNothing);
    expect(find.text('Casino'), findsNothing);
  });

  testWidgets('375×667: the longest seed comment fits without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(375, 667);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final row = seedUsers['bob']!.singleWhere(
      (e) => e['title'] == 'Großeinkauf mit Einkaufszettel',
    );
    final longestComment = seedUsers.values
        .expand((rows) => rows)
        .map((e) => e['description'] as String)
        .reduce((a, b) => a.length >= b.length ? a : b);
    expect(row['description'], longestComment);

    backend.addExpense(
      'alice',
      row['title'] as String,
      (row['amount'] as num).toDouble(),
      verdict: row['verdict'] as int,
      description: row['description'] as String,
      category: row['category'] as String,
      subcategory: row['subcategory'] as String?,
    );
    await startLoggedIn(tester);
    await openSheet(tester, 'Großeinkauf mit Einkaufszettel');

    expect(tester.takeException(), isNull);
    expect(textOf(tester, 'detail-comment'), longestComment);
    expect(textOf(tester, 'detail-mood-label'), 'Proud');
    await tester.ensureVisible(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Edit'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
