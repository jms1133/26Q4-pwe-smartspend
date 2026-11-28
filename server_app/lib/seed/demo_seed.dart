import 'dart:convert';
import 'dart:io';

import 'package:postgres/postgres.dart';
import 'package:server_app/auth/password_hasher.dart';
import 'package:server_app/auth/user_store.dart';
import 'package:server_app/handlers/category_handlers.dart';

/// Default path of the demo data, relative to `server_app/`.
const demoDataPath = 'seed/demo_data.json';

/// Fictional, deliberately public passwords for the local dev DB. A
/// database reachable by others (the live demo) must be seeded with
/// overrides, see [resolveSeedPasswords].
const defaultSeedPasswords = {
  'alice': 'alice-demo-2026',
  'bob': 'bob-demo-2026',
};

/// One expense from `demo_data.json`. The verdict and Pfennig Fuchser's
/// comment are fixed, so seeding never calls `/classify` or the LLM.
class DemoExpense {
  final String title;
  final String category;
  final String? subcategory;
  final double amount;
  final int verdict;
  final String description;

  /// Days before today (local time); 0 would be today, which could lie in
  /// the future depending on [hour]/[minute], so the file uses 1 and more.
  final int daysAgo;
  final int hour;
  final int minute;

  const DemoExpense({
    required this.title,
    required this.category,
    required this.subcategory,
    required this.amount,
    required this.verdict,
    required this.description,
    required this.daysAgo,
    required this.hour,
    required this.minute,
  });

  /// Parses one entry. Throws a [FormatException] naming the entry if a
  /// field is missing, has the wrong type or is out of range, so a typo in
  /// the JSON fails before anything is written.
  factory DemoExpense.fromJson(Map<String, dynamic> json) {
    final title = json['title'];
    final category = json['category'];
    final subcategory = json['subcategory'];
    final amount = json['amount'];
    final verdict = json['verdict'];
    final description = json['description'];
    final daysAgo = json['daysAgo'];
    final time = _timePattern.firstMatch('${json['time']}');

    if (title is! String ||
        category is! String ||
        (subcategory != null && subcategory is! String) ||
        amount is! num ||
        amount <= 0 ||
        verdict is! int ||
        verdict < -2 ||
        verdict > 2 ||
        description is! String ||
        daysAgo is! int ||
        daysAgo < 1 ||
        time == null) {
      throw FormatException('Invalid demo expense: ${jsonEncode(json)}');
    }

    final hour = int.parse(time.group(1)!);
    final minute = int.parse(time.group(2)!);
    if (hour > 23 || minute > 59) {
      throw FormatException('Invalid time in demo expense "$title".');
    }

    return DemoExpense(
      title: title,
      category: category,
      subcategory: subcategory as String?,
      amount: amount.toDouble(),
      verdict: verdict,
      description: description,
      daysAgo: daysAgo,
      hour: hour,
      minute: minute,
    );
  }

  static final _timePattern = RegExp(r'^(\d{2}):(\d{2})$');

  /// The timestamp relative to [now]: the local calendar day [daysAgo] days
  /// earlier at [hour]:[minute]. `DateTime(y, m, d - n)` normalizes day
  /// underflow into the previous month, so no manual month arithmetic.
  DateTime timestampFrom(DateTime now) {
    final local = now.toLocal();
    return DateTime(
      local.year,
      local.month,
      local.day - daysAgo,
      hour,
      minute,
    ).toUtc();
  }
}

class DemoUser {
  final String username;

  /// Newest first, the same order the API and the mood use.
  final List<DemoExpense> expenses;

  const DemoUser(this.username, this.expenses);
}

class DemoData {
  final List<DemoUser> users;

  const DemoData(this.users);

  List<String> get usernames => [for (final user in users) user.username];

  factory DemoData.fromJson(Map<String, dynamic> json) {
    final users = json['users'];
    if (users is! List) {
      throw const FormatException('Demo data needs a "users" list.');
    }
    return DemoData([
      for (final user in users.cast<Map<String, dynamic>>())
        DemoUser(_validUsername(user['username']), [
          for (final expense
              in (user['expenses'] as List).cast<Map<String, dynamic>>())
            DemoExpense.fromJson(expense),
        ]),
    ]);
  }

  /// Reads and parses [path]. `readAsString` decodes UTF-8 by default, so the
  /// umlauts in the comments arrive intact.
  static Future<DemoData> load([String path = demoDataPath]) async {
    final text = await File(path).readAsString();
    return DemoData.fromJson(jsonDecode(text) as Map<String, dynamic>);
  }

  /// Usernames are stored lowercase (see registration), and the seed's
  /// DELETE compares lowercase, so a mixed-case name here would be a bug.
  static String _validUsername(Object? name) {
    if (name is! String || name.isEmpty || name != name.trim().toLowerCase()) {
      throw FormatException('Demo username must be lowercase: "$name".');
    }
    return name;
  }
}

/// The password per demo user. Precedence (highest first): command-line
/// flag in [flags], `SEED_<USERNAME>_PASSWORD` in [environment], then
/// [defaultSeedPasswords]. Throws an [ArgumentError] if a user has no
/// password or a password breaks the 8–72 byte rule of registration.
Map<String, String> resolveSeedPasswords(
  Iterable<String> usernames, {
  Map<String, String> environment = const {},
  Map<String, String?> flags = const {},
}) {
  final result = <String, String>{};
  for (final username in usernames) {
    final password =
        flags[username] ??
        environment['SEED_${username.toUpperCase()}_PASSWORD'] ??
        defaultSeedPasswords[username];
    if (password == null || password.isEmpty) {
      throw ArgumentError('No seed password for "$username".');
    }
    final error = passwordLengthError(password);
    if (error != null) {
      throw ArgumentError('Seed password for "$username": $error');
    }
    result[username] = password;
  }
  return result;
}

/// Replaces the demo users in [db] with the ones from [data]; returns the
/// number of expenses written per username.
///
/// Idempotent and scoped: it deletes only the users named in [data]
/// (`ON DELETE CASCADE` removes their categories and expenses) and recreates
/// them, all in one transaction. Other users are never touched, and an
/// error anywhere rolls back to the previous state.
///
/// The bcrypt hashes are computed before the transaction opens: hashing at
/// cost 12 takes a few hundred milliseconds, and there is no reason to hold
/// row locks during that time.
Future<Map<String, int>> seedDemoData(
  SessionExecutor db,
  PasswordHasher hasher,
  DemoData data,
  Map<String, String> passwords, {
  DateTime Function() now = DateTime.now,
}) async {
  final hashes = <String, String>{};
  for (final username in data.usernames) {
    final password = passwords[username];
    if (password == null) {
      throw ArgumentError('No seed password for "$username".');
    }
    hashes[username] = await hasher.hash(password);
  }
  final seededAt = now();

  return db.runTx((tx) async {
    await tx.execute(
      Sql.named('DELETE FROM users WHERE lower(username) = ANY(@names)'),
      parameters: {'names': TypedValue(Type.textArray, data.usernames)},
    );

    final counts = <String, int>{};
    for (final user in data.users) {
      final userId = await createUserWithDefaults(
        tx,
        user.username,
        hashes[user.username]!,
      );
      for (final expense in user.expenses) {
        await _insertExpense(tx, userId, expense, seededAt);
      }
      counts[user.username] = user.expenses.length;
    }
    return counts;
  });
}

Future<void> _insertExpense(
  Session tx,
  int userId,
  DemoExpense expense,
  DateTime now,
) async {
  // Same find-or-create as the handlers, so a category outside the defaults
  // would be created exactly as if the user had saved it.
  final (:category, created: _) = await findOrCreateCategory(
    tx,
    userId,
    expense.category,
  );
  await tx.execute(
    Sql.named('''
      INSERT INTO expenses
        (user_id, category_id, title, subcategory, description, amount,
         verdict, timestamp)
      VALUES
        (@userId, @categoryId, @title, @subcategory, @description, @amount,
         @verdict, @timestamp)
    '''),
    parameters: {
      'userId': userId,
      'categoryId': category['id'],
      'title': expense.title,
      'subcategory': expense.subcategory,
      'description': expense.description,
      'amount': TypedValue(Type.numeric, expense.amount.toStringAsFixed(2)),
      'verdict': TypedValue(Type.smallInteger, expense.verdict),
      'timestamp': TypedValue(
        Type.timestampWithTimezone,
        expense.timestampFrom(now),
      ),
    },
  );
}
