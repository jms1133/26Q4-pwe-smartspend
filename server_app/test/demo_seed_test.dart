import 'dart:convert';

import 'package:server_app/auth/password_hasher.dart';
import 'package:server_app/db/default_categories.dart';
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

  List<DemoExpense> recentOf(DemoUser user) => [
    for (final e in user.expenses)
      if (e.placement is RelativeDays) e,
  ];

  List<DemoExpense> olderOf(DemoUser user) => [
    for (final e in user.expenses)
      if (e.placement is CalendarDay) e,
  ];

  /// Sum of amounts in cents, so the comparison is exact.
  int centsOf(Iterable<DemoExpense> expenses) =>
      expenses.fold(0, (sum, e) => sum + (e.amount * 100).round());

  /// Local seeding times around the presentation: Julian's seeding day,
  /// the rehearsal reseed and the presentation day itself.
  final seedingDays = {
    '28 Nov': DateTime(2026, 11, 28, 9),
    '30 Nov': DateTime(2026, 11, 30, 20),
    '1 Dec': DateTime(2026, 12, 1, 9),
  };

  Map<String, dynamic> entry(Map<String, dynamic> placement) => {
    'title': 'x',
    'category': 'food',
    'subcategory': null,
    'amount': 1,
    'verdict': 0,
    'description': 'x',
    'time': '10:00',
    ...placement,
  };

  group('demo data file', () {
    test('has alice and bob with 15 recent and 12 older expenses each', () {
      expect(data.usernames, ['alice', 'bob']);
      for (final user in data.users) {
        expect(user.expenses, hasLength(27), reason: user.username);
        expect(recentOf(user), hasLength(15), reason: user.username);
        expect(olderOf(user), hasLength(12), reason: user.username);
      }
    });

    test('recent rows are newest first with distinct days in the last 4 '
        'weeks', () {
      for (final user in data.users) {
        final days = [
          for (final e in recentOf(user)) (e.placement as RelativeDays).daysAgo,
        ];
        expect(days, orderedEquals([...days]..sort()), reason: user.username);
        expect(days.toSet(), hasLength(days.length), reason: user.username);
        expect(days.first, greaterThanOrEqualTo(1));
        expect(days.last, lessThanOrEqualTo(26));
      }
    });

    test('the recent rows come first, so the newest 10 verdicts are the '
        'Step 10 ones', () {
      final newestTen = {
        for (final user in data.users)
          user.username: [for (final e in user.expenses.take(10)) e.verdict],
      };
      expect(newestTen, {
        'alice': [2, 2, 1, 2, 2, 1, 2, 2, 1, 2],
        'bob': [-2, -2, -1, -2, -2, -1, -2, -2, -2, -1],
      });
      for (final user in data.users) {
        expect(
          user.expenses.take(15).every((e) => e.placement is RelativeDays),
          isTrue,
          reason: user.username,
        );
      }
    });

    test('alice spent twice as much in the older month, bob far less', () {
      final alice = demoUser('alice');
      final bob = demoUser('bob');
      // alice: 804,88 -> 402,44 (-50 %); bob: 429,29 -> 1103,28 (+157 %).
      expect(centsOf(olderOf(alice)), 80488);
      expect(centsOf(recentOf(alice)), 40244);
      expect(centsOf(olderOf(bob)), 42929);
      expect(centsOf(recentOf(bob)), 110328);
    });

    test('older rows: mostly wasteful for alice, mostly sensible for bob', () {
      final alice = [for (final e in olderOf(demoUser('alice'))) e.verdict];
      final bob = [for (final e in olderOf(demoUser('bob'))) e.verdict];
      expect(alice.every((v) => v <= 0), isTrue);
      expect(bob.where((v) => v > 0), hasLength(10));
      expect(bob.where((v) => v < 0), hasLength(1));
    });

    test('no comment or title is used twice', () {
      final all = [for (final u in data.users) ...u.expenses];
      final comments = [for (final e in all) e.description];
      expect(comments.toSet(), hasLength(comments.length));
      final titles = [
        for (final u in data.users) ...u.expenses.map((e) => e.title),
      ];
      expect(
        titles.toSet(),
        hasLength(titles.length - 1),
        reason: 'only "Monatsticket Stadtverkehr" appears for both users',
      );
    });

    test('every category is a default category and every subcategory is '
        'a trimmed lowercase tag', () {
      for (final user in data.users) {
        for (final e in user.expenses) {
          expect(defaultCategoryNames, contains(e.category), reason: e.title);
          final sub = e.subcategory;
          if (sub == null) continue;
          expect(sub, isNotEmpty, reason: e.title);
          expect(sub, sub.trim().toLowerCase(), reason: e.title);
        }
      }
    });

    test('keeps umlauts intact (UTF-8)', () {
      final titles = [for (final e in demoUser('alice').expenses) e.title];
      expect(titles, contains('Meal-Prep-Zutaten für die Woche'));
    });

    test('rejects an out-of-range verdict', () {
      expect(
        () => DemoExpense.fromJson({
          ...entry({'daysAgo': 1}),
          'verdict': 3,
        }),
        throwsFormatException,
      );
    });
  });

  group('placement', () {
    for (final MapEntry(key: label, value: now) in seedingDays.entries) {
      test('seeded on $label: recent rows in November, older rows in '
          'October, none in the future', () {
        for (final user in data.users) {
          for (final e in recentOf(user)) {
            final local = data.timestampOf(e, now).toLocal();
            expect((local.year, local.month), (2026, 11), reason: e.title);
          }
          for (final e in olderOf(user)) {
            final local = data.timestampOf(e, now).toLocal();
            expect((local.year, local.month), (2026, 10), reason: e.title);
            expect(local.day, (e.placement as CalendarDay).day);
            expect((local.hour, local.minute), (e.hour, e.minute));
          }
          for (final e in user.expenses) {
            expect(
              data.timestampOf(e, now).isBefore(now),
              isTrue,
              reason: e.title,
            );
          }
        }
      });

      test('seeded on $label: file order is newest first by timestamp', () {
        for (final user in data.users) {
          final times = [
            for (final e in user.expenses) data.timestampOf(e, now),
          ];
          for (var i = 1; i < times.length; i++) {
            expect(
              times[i].isBefore(times[i - 1]),
              isTrue,
              reason: '${user.username}: ${user.expenses[i].title}',
            );
          }
        }
      });
    }

    test('the reference month is the month of the oldest daysAgo row', () {
      // Oldest daysAgo is 26: 1 Dec - 26 days = 5 Nov.
      expect(data.referenceMonth(DateTime(2026, 12, 1, 9)), DateTime(2026, 11));
      // 20 Nov - 26 days = 25 Oct, so the older rows move to September.
      expect(
        data.referenceMonth(DateTime(2026, 11, 20, 9)),
        DateTime(2026, 10),
      );
    });

    test('monthsBack crosses the year boundary', () {
      final older = olderOf(demoUser('alice')).first;
      // 15 Jan 2027 - 26 days = 20 Dec 2026; one month back is November.
      final local = data.timestampOf(older, DateTime(2027, 1, 15, 9)).toLocal();
      expect((local.year, local.month), (2026, 11));
    });

    test('parses daysAgo and monthsBack/day into the two placements', () {
      final recent = DemoExpense.fromJson(entry({'daysAgo': 3}));
      final older = DemoExpense.fromJson(entry({'monthsBack': 1, 'day': 28}));
      expect((recent.placement as RelativeDays).daysAgo, 3);
      final calendar = older.placement as CalendarDay;
      expect((calendar.monthsBack, calendar.day), (1, 28));
    });

    final invalid = <String, Map<String, dynamic>>{
      'no placement': {},
      'daysAgo and monthsBack/day': {'daysAgo': 1, 'monthsBack': 1, 'day': 5},
      'daysAgo and day': {'daysAgo': 1, 'day': 5},
      'monthsBack without day': {'monthsBack': 1},
      'day without monthsBack': {'day': 5},
      'day 29 (not in every month)': {'monthsBack': 1, 'day': 29},
      'day 0': {'monthsBack': 1, 'day': 0},
      'monthsBack 0': {'monthsBack': 0, 'day': 5},
      'daysAgo 0': {'daysAgo': 0},
      'daysAgo as string': {'daysAgo': '1'},
    };
    for (final MapEntry(key: label, value: placement) in invalid.entries) {
      test('rejects $label', () {
        expect(
          () => DemoExpense.fromJson(entry(placement)),
          throwsFormatException,
        );
      });
    }

    test('rejects a file with calendar-day rows but no daysAgo row', () {
      expect(
        () => DemoData.fromJson({
          'users': [
            {
              'username': 'alice',
              'expenses': [
                entry({'monthsBack': 1, 'day': 5}),
              ],
            },
          ],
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
      expect(await seed(), {'alice': 27, 'bob': 27});

      await loginAs('alice', 'alice-demo-2026');
      await loginAs('bob', 'bob-demo-2026');
    });

    test('overridden passwords replace the defaults', () async {
      await seed({'alice': 'secret-alice-pw', 'bob': 'secret-bob-pw'});

      await loginAs('alice', 'secret-alice-pw');
      expect((await server.login('alice', 'alice-demo-2026')).statusCode, 401);
      expect((await server.login('bob', 'bob-demo-2026')).statusCode, 401);
    });

    test('each user has 27 expenses with verdict, comment and the '
        'timestamp from the placement rule', () async {
      final now = DateTime(2026, 12, 1, 9);
      await seedDemoData(server.pool, hasher, data, passwords, now: () => now);

      for (final name in ['alice', 'bob']) {
        final expenses = await expensesOf(
          await loginAs(name, passwords[name]!),
        );
        expect(expenses, hasLength(27), reason: name);
        final byTitle = {for (final e in demoUser(name).expenses) e.title: e};
        for (final e in expenses) {
          expect(e['verdict'], isA<int>());
          expect(e['description'], isNotEmpty);
          final ts = DateTime.parse(e['timestamp'] as String);
          expect(
            ts,
            data.timestampOf(byTitle[e['title']]!, now),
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

      expect(await seed(), {'alice': 27, 'bob': 27});

      final second = await expensesOf(
        await loginAs('alice', passwords['alice']!),
      );
      expect(second, hasLength(27));
      expect([
        for (final e in second) e['id'],
      ], isNot(anyElement(isIn(firstIds))));
      final bob = await expensesOf(await loginAs('bob', passwords['bob']!));
      expect(bob, hasLength(27));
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
            placement: RelativeDays(1),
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
