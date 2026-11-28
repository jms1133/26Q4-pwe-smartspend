import 'package:flutter_application_1/app_services.dart';
import 'package:flutter_application_1/models/mood.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openapi/api.dart';

import 'support/fake_backend.dart';

void main() {
  // onSessionEnded reads navigatorKey.currentState, which needs the
  // widgets binding.
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeBackend backend;
  late AppServices services;

  DateTime day(int d) => DateTime.utc(2026, 11, d);

  setUp(() {
    backend = FakeBackend()
      ..users['alice'] = 'alice-password'
      ..users['bob'] = 'bob-password';
    services = AppServices.create(
      basePath: 'http://test',
      store: MemoryTokenStore(),
    );
    services.apiClient.client = backend.client;
  });

  Future<void> loadAs(String user) async {
    await services.auth.login(user, '$user-password');
    await services.expenses.loadExpenses();
  }

  test('no expenses: neutral mood and no comment', () async {
    await loadAs('alice');

    expect(services.expenses.mood, Mood.neutral);
    expect(services.expenses.latestVerdictComment, isNull);
  });

  test('mood uses timestamp order, not list order', () async {
    // List order: the two oldest -2 first, the newest +2s last. Only the
    // newest 10 count, so the result is proud only if sorted by time.
    backend
      ..addExpense('alice', 'Old 1', 1, verdict: -2, timestamp: day(1))
      ..addExpense('alice', 'Old 2', 1, verdict: -2, timestamp: day(2));
    for (var i = 0; i < 10; i++) {
      backend.addExpense(
        'alice',
        'New $i',
        1,
        verdict: 2,
        timestamp: day(10 + i),
      );
    }
    await loadAs('alice');

    expect(services.expenses.expenses.first.title, 'Old 1');
    expect(services.expenses.mood, Mood.proud);
  });

  test('expenses without a verdict are ignored', () async {
    backend
      ..addExpense('alice', 'Manual', 50, timestamp: day(20))
      ..addExpense('alice', 'Casino', 200, verdict: -2, timestamp: day(5));
    await loadAs('alice');

    expect(services.expenses.mood, Mood.despairing);
  });

  test('latestVerdictComment is the comment of the newest verdict', () async {
    backend
      ..addExpense(
        'alice',
        'Coffee',
        4.5,
        verdict: -1,
        description: 'Bean water.',
        timestamp: day(3),
      )
      ..addExpense(
        'alice',
        'Savings',
        200,
        verdict: 2,
        description: 'A receipt in my eye.',
        timestamp: day(9),
      )
      ..addExpense(
        'alice',
        'Manual',
        10,
        description: 'typed by hand',
        timestamp: day(15),
      );
    await loadAs('alice');

    expect(services.expenses.latestVerdictComment, 'A receipt in my eye.');
  });

  test('same timestamp: the higher id is newer', () async {
    backend
      ..addExpense(
        'alice',
        'First',
        1,
        verdict: -2,
        description: 'first',
        timestamp: day(4),
      )
      ..addExpense(
        'alice',
        'Second',
        1,
        verdict: 2,
        description: 'second',
        timestamp: day(4),
      );
    await loadAs('alice');

    expect(services.expenses.latestVerdictComment, 'second');
  });

  test("after logout and bob's login the mood is bob's", () async {
    for (var i = 0; i < 3; i++) {
      backend
        ..addExpense('alice', 'Fund $i', 100, verdict: 2, timestamp: day(i + 1))
        ..addExpense(
          'bob',
          'Casino $i',
          100,
          verdict: -2,
          description: 'Bob casino $i',
          timestamp: day(i + 1),
        );
    }
    await loadAs('alice');
    expect(services.expenses.mood, Mood.proud);

    await services.auth.logout();
    expect(services.expenses.mood, Mood.neutral);
    expect(services.expenses.latestVerdictComment, isNull);

    await loadAs('bob');
    expect(services.expenses.mood, Mood.despairing);
    expect(services.expenses.latestVerdictComment, 'Bob casino 2');
  });

  test('adding a classified expense updates the mood and notifies', () async {
    await loadAs('alice');
    var notified = 0;
    services.expenses.addListener(() => notified++);

    await services.expenses.addExpense(
      ExpenseInput(
        title: 'Emergency fund',
        category: 'savings',
        amount: 200,
        description: 'Not crying.',
        verdict: 2,
      ),
    );

    expect(notified, greaterThanOrEqualTo(1));
    expect(services.expenses.mood, Mood.proud);
    expect(services.expenses.latestVerdictComment, 'Not crying.');
  });
}
