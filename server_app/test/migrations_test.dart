import 'dart:io';

import 'package:postgres/postgres.dart';
import 'package:server_app/db/db_config.dart';
import 'package:server_app/db/migrations.dart';
import 'package:test/test.dart';

import 'support/test_database.dart';

void main() {
  group('loadMigrations', () {
    late Directory dir;

    setUp(() => dir = Directory.systemTemp.createTempSync('migrations_test_'));
    tearDown(() => dir.deleteSync(recursive: true));

    void write(String name, [String sql = 'SELECT 1;']) =>
        File('${dir.path}/$name').writeAsStringSync(sql);

    test('returns files sorted by version and ignores non-SQL files', () {
      write('010_later.sql');
      write('002_second.sql');
      write('001_first.sql', 'CREATE TABLE t ();');
      write('README.md', 'not a migration');

      final migrations = loadMigrations(dir.path);

      expect(migrations.map((m) => m.version), [1, 2, 10]);
      expect(migrations.map((m) => m.name), ['first', 'second', 'later']);
      expect(migrations.first.sql, 'CREATE TABLE t ();');
    });

    test('rejects a .sql file with an invalid name', () {
      write('001_first.sql');
      write('add_users.sql');
      expect(() => loadMigrations(dir.path), throwsStateError);
    });

    test('rejects two files with the same version', () {
      write('001_first.sql');
      write('1_also_first.sql');
      expect(() => loadMigrations(dir.path), throwsStateError);
    });

    test('rejects a missing directory', () {
      expect(
        () => loadMigrations('${dir.path}/does_not_exist'),
        throwsStateError,
      );
    });

    test('the repository migrations directory loads', () {
      final migrations = loadMigrations('migrations');
      expect(migrations.map((m) => m.version).take(3), [1, 2, 3]);
      expect(migrations.first.name, 'initial_schema');
      expect(migrations[1].name, 'users');
      expect(migrations[2].name, 'expense_verdict');
    });
  });

  group('applyMigrations', () {
    final databases = TestDatabases();
    late String testDatabase;
    late Connection db;

    setUp(() async {
      testDatabase = await databases.create();
      db = await Connection.open(
        databases.baseConfig.withDatabase(testDatabase).endpoint,
        settings: const ConnectionSettings(sslMode: DbConfig.sslMode),
      );
    });

    tearDown(() async {
      await db.close();
      await databases.drop(testDatabase);
    });

    Future<List<int>> recordedVersions() async {
      final rows = await db.execute(
        'SELECT version FROM schema_version ORDER BY 1',
      );
      return rows.map((r) => r[0] as int).toList();
    }

    Future<bool> tableExists(String name) async {
      final rows = await db.execute(
        Sql.named('SELECT to_regclass(@name) IS NOT NULL'),
        parameters: {'name': name},
      );
      return rows.first[0] as bool;
    }

    // Versions far above the repository's, so new repository migrations
    // don't collide with these test-only ones.
    const second = Migration(
      version: 900,
      name: 'add_notes',
      sql: 'CREATE TABLE notes (id INTEGER PRIMARY KEY);',
    );

    test('applies pending migrations once and records them', () async {
      final repo = loadMigrations('migrations');

      final repoVersions = repo.map((m) => m.version).toList();

      expect(await applyMigrations(db, repo), repoVersions);
      expect(await recordedVersions(), repoVersions);
      expect(await tableExists('expenses'), isTrue);
      expect(await tableExists('users'), isTrue);

      // 002 deletes the global seed categories from 001; seeds are now
      // copied per user on registration.
      final seeded = await db.execute('SELECT count(*) FROM categories');
      expect(seeded.first[0], 0);

      expect(await applyMigrations(db, repo), isEmpty);
      expect(await applyMigrations(db, [...repo, second]), [900]);
      expect(await recordedVersions(), [...repoVersions, 900]);
      expect(await tableExists('notes'), isTrue);
    });

    test('rolls back everything when a migration fails', () async {
      const broken = Migration(
        version: 901,
        name: 'broken',
        sql: 'CREATE TABLE half_done (id INTEGER); SELECT * FROM missing;',
      );
      final repo = loadMigrations('migrations');

      await expectLater(
        applyMigrations(db, [...repo, second, broken]),
        throwsA(isA<ServerException>()),
      );

      // Nothing from this call survives, not even migration 1 or the
      // schema_version table it would have created.
      expect(await tableExists('schema_version'), isFalse);
      expect(await tableExists('expenses'), isFalse);
      expect(await tableExists('notes'), isFalse);
      expect(await tableExists('half_done'), isFalse);
    });

    group('003 expense verdict', () {
      final repo = loadMigrations('migrations');
      final upTo2 = repo.where((m) => m.version <= 2).toList();

      /// One user, one category and one expense, inserted at schema 2.
      Future<void> insertExpenseAtSchema2() async {
        await applyMigrations(db, upTo2);
        await db.execute('''
          WITH u AS (
            INSERT INTO users (username, password_hash)
            VALUES ('alice', 'x') RETURNING id
          ), c AS (
            INSERT INTO categories (user_id, name)
            SELECT id, 'food' FROM u RETURNING user_id, id
          )
          INSERT INTO expenses (user_id, category_id, title, amount)
          SELECT user_id, id, 'Bread', 2.5 FROM c
        ''');
      }

      Future<Object?> setVerdict(Object? value) => db.execute(
        Sql.named('UPDATE expenses SET verdict = @v'),
        parameters: {'v': TypedValue(Type.smallInteger, value)},
      );

      test('adds a nullable column and keeps existing expenses', () async {
        await insertExpenseAtSchema2();

        expect(await applyMigrations(db, repo), [3]);

        final rows = await db.execute('SELECT title, verdict FROM expenses');
        expect(rows.single[0], 'Bread');
        expect(rows.single[1], isNull);
        final nullable = await db.execute('''
          SELECT is_nullable FROM information_schema.columns
          WHERE table_name = 'expenses' AND column_name = 'verdict'
        ''');
        expect(nullable.single[0], 'YES');
      });

      test('CHECK accepts -2..2 and null', () async {
        await insertExpenseAtSchema2();
        await applyMigrations(db, repo);

        for (final value in [-2, -1, 0, 1, 2, null]) {
          await setVerdict(value);
          final rows = await db.execute('SELECT verdict FROM expenses');
          expect(rows.single[0], value);
        }
      });

      test('CHECK rejects 3 and -3', () async {
        await insertExpenseAtSchema2();
        await applyMigrations(db, repo);

        for (final value in [3, -3]) {
          await expectLater(
            setVerdict(value),
            throwsA(
              isA<ServerException>().having(
                (e) => e.constraintName,
                'constraintName',
                'expenses_verdict_range',
              ),
            ),
          );
        }
      });
    });

    test('refuses a database with a version the code does not know', () async {
      final repo = loadMigrations('migrations');
      await applyMigrations(db, [...repo, second]);

      expect(() => applyMigrations(db, repo), throwsStateError);
    });
  });
}
