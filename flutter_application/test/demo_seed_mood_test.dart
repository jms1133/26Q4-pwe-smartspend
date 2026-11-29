import 'package:flutter_application_1/app_services.dart';
import 'package:flutter_application_1/models/mood.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/demo_seed_fixture.dart';
import 'support/fake_backend.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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

  Future<void> loadSeedUser(String username) =>
      loadSeedUserInto(backend, services, username);

  test('seed file has alice and bob with 27 expenses each', () {
    expect(seedUsers.keys, ['alice', 'bob']);
    expect(seedUsers['alice'], hasLength(27));
    expect(seedUsers['bob'], hasLength(27));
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
        seedUsers[name]!.first['description'],
        reason: name,
      );
      await services.auth.logout();
    }
  });
}
