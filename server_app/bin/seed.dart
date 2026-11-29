import 'dart:io';

import 'package:args/args.dart';
import 'package:server_app/auth/auth_config.dart';
import 'package:server_app/auth/password_hasher.dart';
import 'package:server_app/db/database.dart';
import 'package:server_app/db/db_config.dart';
import 'package:server_app/seed/demo_seed.dart';

/// Seeds the demo users alice and bob. Run by hand from `server_app/`:
///
///     dart run bin/seed.dart [--database smart_spend_demo]
///
/// Never called by the server, the migrations or CI.
///
/// The analytics comparison then shows the month of the recent rows against
/// the month before; seeding before the 27th of a month shifts both months
/// back by one.
Future<void> main(List<String> args) async {
  final parser = ArgParser()
    ..addOption(
      'database',
      help: 'Target database (overrides POSTGRES_DB). Must already exist.',
    )
    ..addOption('alice-password', help: 'Overrides SEED_ALICE_PASSWORD.')
    ..addOption('bob-password', help: 'Overrides SEED_BOB_PASSWORD.')
    ..addOption('data', defaultsTo: demoDataPath, help: 'Demo data JSON.')
    ..addFlag('help', abbr: 'h', negatable: false);

  final ArgResults options;
  try {
    options = parser.parse(args);
  } on FormatException catch (e) {
    stderr.writeln('${e.message}\n\n${parser.usage}');
    exit(64);
  }
  if (options.flag('help')) {
    print('Usage: dart run bin/seed.dart [options]\n\n${parser.usage}');
    return;
  }

  // Same layering as the server: repo-root .env below the process env.
  final environment = {...readEnvFile('../.env'), ...Platform.environment};
  final database = options.option('database');

  final data = await DemoData.load(options.option('data')!);
  final passwords = resolveSeedPasswords(
    data.usernames,
    environment: environment,
    flags: {
      'alice': options.option('alice-password'),
      'bob': options.option('bob-password'),
    },
  );

  final authConfig = AuthConfig.fromEnvironment(environment: environment);
  final hasher = await PasswordHasher.create(authConfig.bcryptCost);

  final dbConfig = DbConfig.fromEnvironment(
    environment: {...environment, 'POSTGRES_DB': ?database},
  );
  print(
    'Seeding database "${dbConfig.database}" on '
    '${dbConfig.host}:${dbConfig.port} ...',
  );

  // Applies pending migrations first, like the server at startup.
  final pool = await openExpenseDatabase(dbConfig);
  try {
    final counts = await seedDemoData(pool, hasher, data, passwords);
    counts.forEach((user, n) => print('  $user: $n expenses'));
    print('Done.');
  } finally {
    await pool.close();
  }
}
