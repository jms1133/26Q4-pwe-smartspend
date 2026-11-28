import 'dart:convert';

import 'package:postgres/postgres.dart';
import 'package:server_app/db/default_categories.dart';

const minPasswordBytes = 8;

/// bcrypt only uses the first 72 bytes of a password and silently ignores
/// the rest, so longer passwords are rejected instead of being truncated.
const maxPasswordBytes = 72;

/// The error message for a password outside [minPasswordBytes] to
/// [maxPasswordBytes] bytes (UTF-8), or null if its length is valid. Shared by
/// registration and the seed script, so both apply the same rule.
String? passwordLengthError(String password) {
  final bytes = utf8.encode(password).length;
  if (bytes < minPasswordBytes || bytes > maxPasswordBytes) {
    return 'Password must be $minPasswordBytes-$maxPasswordBytes bytes '
        'long (UTF-8).';
  }
  return null;
}

/// Inserts a user and copies the default categories for them; returns the
/// new user id. Used by `POST /auth/register` and the seed script, so a
/// seeded user looks exactly like a registered one.
///
/// Call it inside a transaction ([tx] from `runTx`): then a user without
/// categories (or categories without a user) can never be committed. A taken
/// username throws a [UniqueViolationException] on
/// `users_username_lower_key`; the caller decides what that means.
Future<int> createUserWithDefaults(
  Session tx,
  String username,
  String passwordHash,
) async {
  final rows = await tx.execute(
    Sql.named('''
      INSERT INTO users (username, password_hash)
      VALUES (@username, @hash)
      RETURNING id
    '''),
    parameters: {'username': username, 'hash': passwordHash},
  );
  final id = rows.first[0] as int;
  await tx.execute(
    Sql.named('''
      INSERT INTO categories (user_id, name)
      SELECT @userId, unnest(@names)
    '''),
    parameters: {
      'userId': id,
      'names': TypedValue(Type.textArray, defaultCategoryNames),
    },
  );
  return id;
}
