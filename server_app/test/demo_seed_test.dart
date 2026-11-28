import 'dart:convert';

import 'package:server_app/auth/password_hasher.dart';
import 'package:server_app/seed/demo_seed.dart';
import 'package:test/test.dart';

import 'support/test_server.dart';

void main() {
  late TestServer server;
  late DemoData data;
  late PasswordHasher hasher;

  final passwords = Map.of(defaultSeedPasswords);

  setUp(() async {
    server = TestServer();
    await server.start();
    data = await DemoData.load();
    hasher = server.auth.passwords;
  });

  tearDown(() => server.stop());

  Future<Map<String, int>> seed([Map<String, String>? overrides]) =>
      seedDemoData(server.pool, hasher, data, overrides ?? passwords);

  Future<ApiClient> loginAs(String username, String password) async {
    final response = await server.login(username, password);
    expect(response.statusCode, 200, reason: 'login $username');
    final token = jsonDecode(response.body)['token'] as String;
    return server.client(token);
  }

  Future<List<Map<String, dynamic>>> expensesOf(ApiClient client) async {
    final response = await client.get('/expenses');
    expect(response.statusCode, 200);
    return (jsonDecode(response.body) as List).cast<Map<String, dynamic>>();
  }

  DemoUser demoUser(String name) =>
      data.users.singleWhere((user) => user.username == name);

  group('demo data file', () {
    test('has alice and bob with 15 expenses each', () {
      expect(data.usernames, ['alice', 'bob']);
      for (final user in data.users) {
        expect(user.expenses, hasLength(15), reason: user.username);
      }
    });

    test('is ordered newest first with distinct days in the last 4 weeks', () {
      for (final user in data.users) {
        final days = [for (final e in user.expenses) e.daysAgo];
        expect(days, orderedEquals([...days]..sort()), reason: user.username);
        expect(days.toSet(), hasLength(days.length), reason: user.username);
        expect(days.first, greaterThanOrEqualTo(1));
        expect(days.last, lessThanOrEqualTo(26));
      }
    });

    test('keeps umlauts intact (UTF-8)', () {
      final titles = [for (final e in demoUser('alice').expenses) e.title];
      expect(titles, contains('Meal-Prep-Zutaten für die Woche'));
    });

    test('rejects an out-of-range verdict', () {
      expect(
        () => DemoExpense.fromJson({
          'title': 'x',
          'category': 'food',
          'subcategory': null,
          'amount': 1,
          'verdict': 3,
          'description': 'x',
          'daysAgo': 1,
          'time': '10:00',
        }),
        throwsFormatException,
      );
    });
  });

  group('resolveSeedPasswords', () {
    test('uses the documented defaults without overrides', () {
      expect(resolveSeedPasswords(['alice', 'bob']), defaultSeedPasswords);
    });

    test('env overrides the default, the flag overrides the env', () {
      final result = resolveSeedPasswords(
        ['alice', 'bob'],
        environment: {
          'SEED_ALICE_PASSWORD': 'alice-from-env',
          'SEED_BOB_PASSWORD': 'bob-from-env',
        },
        flags: {'alice': 'alice-from-flag', 'bob': null},
      );
      expect(result, {'alice': 'alice-from-flag', 'bob': 'bob-from-env'});
    });

    test('rejects an override shorter than 8 bytes', () {
      expect(
        () => resolveSeedPasswords(
          ['alice'],
          environment: {'SEED_ALICE_PASSWORD': 'short'},
        ),
        throwsArgumentError,
      );
    });

    test('rejects an override longer than 72 bytes', () {
      expect(
        () => resolveSeedPasswords(['bob'], flags: {'bob': 'ä' * 37}),
        throwsArgumentError,
      );
    });
  });

  group('seedDemoData', () {
    test('alice and bob log in with the default passwords', () async {
      expect(await seed(), {'alice': 15, 'bob': 15});

      await loginAs('alice', 'alice-demo-2026');
      await loginAs('bob', 'bob-demo-2026');
    });

    test('overridden passwords replace the defaults', () async {
      await seed({'alice': 'secret-alice-pw', 'bob': 'secret-bob-pw'});

      await loginAs('alice', 'secret-alice-pw');
      expect((await server.login('alice', 'alice-demo-2026')).statusCode, 401);
      expect((await server.login('bob', 'bob-demo-2026')).statusCode, 401);
    });

    test('each user has 15 expenses with verdict, comment and a recent '
        'timestamp', () async {
      await seed();
      final now = DateTime.now().toUtc();

      for (final name in ['alice', 'bob']) {
        final expenses = await expensesOf(
          await loginAs(name, passwords[name]!),
        );
        expect(expenses, hasLength(15), reason: name);
        for (final e in expenses) {
          expect(e['verdict'], isA<int>());
          expect(e['description'], isNotEmpty);
          final ts = DateTime.parse(e['timestamp'] as String);
          expect(ts.isBefore(now), isTrue, reason: '${e['title']}');
          expect(
            now.difference(ts),
            lessThan(const Duration(days: 28)),
            reason: '${e['title']}',
          );
        }
      }
    });

    test(
      'verdict order from the API matches the JSON (newest first)',
      () async {
        await seed();

        for (final name in ['alice', 'bob']) {
          final expenses = await expensesOf(
            await loginAs(name, passwords[name]!),
          );
          final apiVerdicts = [for (final e in expenses) e['verdict']];
          final apiTitles = [for (final e in expenses) e['title']];
          final user = demoUser(name);
          expect(apiVerdicts, [for (final e in user.expenses) e.verdict]);
          expect(apiTitles, [for (final e in user.expenses) e.title]);
        }
      },
    );

    test('each user gets the 9 default categories', () async {
      await seed();

      for (final name in ['alice', 'bob']) {
        final client = await loginAs(name, passwords[name]!);
        final response = await client.get('/categories');
        expect(jsonDecode(response.body) as List, hasLength(9), reason: name);
      }
    });

    test('a second run recreates the same data with new ids', () async {
      await seed();
      final firstIds = [
        for (final e in await expensesOf(
          await loginAs('alice', passwords['alice']!),
        ))
          e['id'],
      ];

      expect(await seed(), {'alice': 15, 'bob': 15});

      final second = await expensesOf(
        await loginAs('alice', passwords['alice']!),
      );
      expect(second, hasLength(15));
      expect([
        for (final e in second) e['id'],
      ], isNot(anyElement(isIn(firstIds))));
      final bob = await expensesOf(await loginAs('bob', passwords['bob']!));
      expect(bob, hasLength(15));
      final users = await server.pool.execute('SELECT count(*) FROM users');
      expect(users.first[0], 2);
    });

    test('other users and their expenses are untouched', () async {
      final carol = await server.signUp('carol');
      final created = await carol.postJson('/expenses', {
        'title': 'Brot',
        'category': 'food',
        'amount': 3.2,
      });
      expect(created.statusCode, 201);

      await seed();
      await seed();

      final expenses = await expensesOf(carol);
      expect(expenses, hasLength(1));
      expect(expenses.single['id'], jsonDecode(created.body)['id']);
      expect((await server.login('carol')).statusCode, 200);
    });

    test('a failure rolls back and keeps the previous seed', () async {
      await seed();
      final before = await expensesOf(
        await loginAs('alice', passwords['alice']!),
      );

      final broken = DemoData([
        demoUser('alice'),
        DemoUser('bob', [
          DemoExpense(
            title: 'too expensive',
            category: 'food',
            subcategory: null,
            // Above the NUMERIC(12,2) limit: the INSERT fails inside the
            // transaction, after alice has already been recreated.
            amount: 1e12,
            verdict: 0,
            description: 'x',
            daysAgo: 1,
            hour: 10,
            minute: 0,
          ),
        ]),
      ]);
      await expectLater(
        seedDemoData(server.pool, hasher, broken, passwords),
        throwsA(anything),
      );

      final after = await expensesOf(
        await loginAs('alice', passwords['alice']!),
      );
      expect(
        [for (final e in after) e['id']],
        [for (final e in before) e['id']],
      );
    });
  });
}
