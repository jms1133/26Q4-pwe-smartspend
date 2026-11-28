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

  /// Loads [username]'s seed expenses into the fake backend and logs in.
  /// They are added oldest first, the reverse of the file and of the real
  /// API, so the mood only comes out right if the provider sorts by time.
  Future<void> loadSeedUser(String username) async {
    final seededAt = DateTime.utc(2026, 12, 1, 9);
    backend.users[username] = '$username-password';
    for (final e in users[username]!.reversed) {
      final [hour, minute] = (e['time'] as String)
          .split(':')
          .map(int.parse)
          .toList();
      final day = seededAt.subtract(Duration(days: e['daysAgo'] as int));
      backend.addExpense(
        username,
        e['title'] as String,
        (e['amount'] as num).toDouble(),
        verdict: e['verdict'] as int,
        description: e['description'] as String,
        timestamp: DateTime.utc(day.year, day.month, day.day, hour, minute),
      );
    }
    await services.auth.login(username, '$username-password');
    await services.expenses.loadExpenses();
  }

  test('seed file has alice and bob with 15 expenses each', () {
    expect(users.keys, ['alice', 'bob']);
    expect(users['alice'], hasLength(15));
    expect(users['bob'], hasLength(15));
  });

  test('seeded alice makes Pfennig Fuchser proud', () async {
    await loadSeedUser('alice');

    expect(services.expenses.expenses, hasLength(15));
    expect(services.expenses.mood, Mood.proud);
  });

  test('seeded bob makes Pfennig Fuchser despairing', () async {
    await loadSeedUser('bob');

    expect(services.expenses.mood, Mood.despairing);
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
