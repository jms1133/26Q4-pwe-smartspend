import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_application_1/app_services.dart';
import 'package:flutter_application_1/main.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_backend.dart';

/// The form never shows the verdict, so these tests check what it sends:
/// PUT replaces the whole expense, and a missing verdict would clear it.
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

  /// The form is a lazy [ListView]: widgets below the fold are not built
  /// yet, so `ensureVisible` can't find them. Scroll the form's own
  /// [Scrollable] (the first one under the ListView; text fields have
  /// their own) until [finder] is built and on screen.
  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      100,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  /// Body of the last [method] request to `/expenses` or `/expenses/{id}`;
  /// `/classify` is a POST too and must not match.
  /// Edit lives in the detail sheet: tap the tile, then Edit.
  Future<void> openEdit(WidgetTester tester, String title) async {
    await tester.tap(find.text(title));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();
  }

  Map<String, dynamic> lastExpenseBody(String method) => jsonDecode(
    backend.requests
        .lastWhere(
          (r) => r.method == method && r.url.path.startsWith('/expenses'),
        )
        .body,
  ) as Map<String, dynamic>;

  testWidgets('editing an expense keeps its verdict', (tester) async {
    backend.addExpense(
      'alice',
      'Casino',
      200,
      verdict: -2,
      description: 'Zweihundert Euro.',
    );
    await startLoggedIn(tester);

    await openEdit(tester, 'Casino');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Title'),
      'Casino night',
    );
    await tapVisible(tester, find.text('Save Changes'));

    expect(lastExpenseBody('PUT')['verdict'], -2);
    expect(backend.expensesOf('alice').single['verdict'], -2);
    expect(backend.expensesOf('alice').single['title'], 'Casino night');
  });

  testWidgets('editing an expense without a verdict keeps it null', (
    tester,
  ) async {
    backend.addExpense('alice', 'Manual entry', 10);
    await startLoggedIn(tester);

    await openEdit(tester, 'Manual entry');
    await tapVisible(tester, find.text('Save Changes'));

    expect(lastExpenseBody('PUT')['verdict'], isNull);
  });

  testWidgets('creating after a parse sends the parsed verdict', (
    tester,
  ) async {
    backend.classifyResult = {
      'title': 'Emergency fund',
      'category': 'savings',
      'amount': 200,
      'subcategory': null,
      'description': 'An old receipt flew into my eye.',
      'verdict': 2,
    };
    await startLoggedIn(tester);

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Describe your expense'),
      '200€ into the emergency fund',
    );
    await tester.tap(find.text('Parse with AI'));
    await tester.pumpAndSettle();
    expect(
      find.widgetWithText(TextFormField, 'Emergency fund'),
      findsOneWidget,
    );
    // The "Review the fields" SnackBar covers the bottom of the form.
    tester
        .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
        .removeCurrentSnackBar();
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Add Expense'));

    expect(lastExpenseBody('POST')['verdict'], 2);
    expect(backend.expensesOf('alice').single['verdict'], 2);
  });

  testWidgets('manual entry without a parse sends no verdict', (tester) async {
    await startLoggedIn(tester);

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Title'),
      'Groceries',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Amount (€)'),
      '48',
    );
    await tapVisible(tester, find.text('Add Expense'));

    expect(lastExpenseBody('POST')['verdict'], isNull);
    expect(backend.expensesOf('alice').single['verdict'], isNull);
  });
}
