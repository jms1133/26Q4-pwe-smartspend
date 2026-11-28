import 'dart:convert';
import 'dart:io';

import 'package:flutter_application_1/app_services.dart';
import 'package:flutter_application_1/models/mood.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_backend.dart';

/// The seed data the server script writes (Step 10). `flutter test` runs in
/// `flutter_application/`, so the path is relative to that.
const _seedFile = '../server_app/seed/demo_data.json';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final seed = jsonDecode(File(_seedFile).readAsStringSync()) as Map;
  final users = {
    for (final user in (seed['users'] as List).cast<Map<String, dynamic>>())
      user['username'] as String: (user['expenses'] as List)
          .cast<Map<String, dynamic>>(),
  };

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

  /// The seeding moment: the presentation day, local time.
  final seededAt = DateTime(2026, 12, 1, 9);

  /// Same placement rule as `DemoData.timestampOf` in
  /// `server_app/lib/seed/demo_seed.dart`: `daysAgo` counts back from the
  /// seeding day; `monthsBack` + `day` counts back from the month of the
  /// oldest `daysAgo` row in the file. Local time, sent as UTC.
  final oldestDaysAgo = [
    for (final expenses in users.values)
      for (final e in expenses)
        if (e['daysAgo'] case final int days) days,
  ].reduce((a, b) => a > b ? a : b);
  final oldestDay = DateTime(
    seededAt.year,
    seededAt.month,
    seededAt.day - oldestDaysAgo,
  );

  DateTime timestampOf(Map<String, dynamic> e) {
    final [hour, minute] = (e['time'] as String)
        .split(':')
        .map(int.parse)
        .toList();
    final local = switch (e) {
      {'daysAgo': final int days} => DateTime(
        seededAt.year,
        seededAt.month,
        seededAt.day - days,
        hour,
        minute,
      ),
      {'monthsBack': final int months, 'day': final int day} => DateTime(
        oldestDay.year,
        oldestDay.month - months,
        day,
        hour,
        minute,
      ),
      _ => throw FormatException('No placement: ${e['title']}'),
    };
    return local.toUtc();
  }

  /// Loads [username]'s seed expenses into the fake backend and logs in.
  /// They are added oldest first, the reverse of the file and of the real
  /// API, so the mood only comes out right if the provider sorts by time.
  Future<void> loadSeedUser(String username) async {
    backend.users[username] = '$username-password';
    for (final e in users[username]!.reversed) {
      backend.addExpense(
        username,
        e['title'] as String,
        (e['amount'] as num).toDouble(),
        verdict: e['verdict'] as int,
        description: e['description'] as String,
        timestamp: timestampOf(e),
      );
    }
    await services.auth.login(username, '$username-password');
    await services.expenses.loadExpenses();
  }

  test('seed file has alice and bob with 27 expenses each', () {
    expect(users.keys, ['alice', 'bob']);
    expect(users['alice'], hasLength(27));
    expect(users['bob'], hasLength(27));
  });

  test('seeded alice makes Pfennig Fuchser proud', () async {
    await loadSeedUser('alice');

    expect(services.expenses.expenses, hasLength(27));
    expect(services.expenses.mood, Mood.proud);
  });

  test('seeded bob makes Pfennig Fuchser despairing', () async {
    await loadSeedUser('bob');

    expect(services.expenses.mood, Mood.despairing);
  });

  test('seeded on 1 Dec: November vs October is -50 % for alice and '
      '+157 % for bob', () async {
    final november = DateTime(2026, 11, 15);
    final expected = {
      'alice': (nov: 402.44, oct: 804.88, change: -0.50),
      'bob': (nov: 1103.28, oct: 429.29, change: 1.57),
    };
    for (final MapEntry(key: name, value: want) in expected.entries) {
      await loadSeedUser(name);
      final provider = services.expenses;

      expect(
        provider.currentMonthTotal(now: november),
        closeTo(want.nov, 1e-9),
      );
      expect(provider.lastMonthTotal(now: november), closeTo(want.oct, 1e-9));
      expect(
        provider.monthOverMonthChange(now: november),
        closeTo(want.change, 0.005),
        reason: name,
      );
      expect(provider.currentMonthTotal(now: seededAt), 0, reason: name);
      await services.auth.logout();
    }
  });

  test('the speech bubble shows the newest seeded comment', () async {
    for (final name in ['alice', 'bob']) {
      await loadSeedUser(name);

      expect(
        services.expenses.latestVerdictComment,
        users[name]!.first['description'],
        reason: name,
      );
      await services.auth.logout();
    }
  });
}
