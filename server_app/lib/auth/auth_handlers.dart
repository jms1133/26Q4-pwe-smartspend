import 'dart:convert';
import 'dart:io';

import 'package:postgres/postgres.dart';
import 'package:server_app/auth/auth_services.dart';
import 'package:server_app/auth/rate_limiter.dart';
import 'package:server_app/auth/user_store.dart';
import 'package:shelf/shelf.dart';

final _usernamePattern = RegExp(r'^[a-z0-9._-]{3,32}$');

/// Validated, normalized credentials from a request body.
typedef _Credentials = ({String username, String password});

/// `POST /auth/register`: creates a user and copies the default categories
/// for them. 201 `User`, 400 invalid input, 409 username taken, 429 too many
/// attempts from this IP.
Future<Response> registerHandler(
  Request request,
  Pool db,
  AuthServices auth,
) async {
  try {
    // Every attempt counts, valid or not: the limit exists because a 409
    // reveals that a username is taken.
    final ipKey = _clientIp(request);
    final wait = auth.registerLimiter.retryAfter(ipKey);
    if (wait != null) return _tooManyRequests(wait);
    auth.registerLimiter.record(ipKey);

    final parsed = _parseCredentials(await request.readAsString());
    if (parsed.error != null) return Response.badRequest(body: parsed.error);
    final credentials = parsed.credentials!;

    final passwordHash = await auth.passwords.hash(credentials.password);

    final int userId;
    try {
      userId = await db.runTx(
        (tx) => createUserWithDefaults(tx, credentials.username, passwordHash),
      );
    } on UniqueViolationException catch (e) {
      // Checking the database's unique index instead of a SELECT first: two
      // simultaneous registrations of the same name can't both pass.
      if (e.constraintName != 'users_username_lower_key') rethrow;
      return Response(409, body: 'Username is already taken.');
    }

    return Response(
      201,
      body: jsonEncode({'id': userId, 'username': credentials.username}),
      headers: {'Content-Type': 'application/json'},
    );
  } catch (e) {
    print('Error in registerHandler: $e');
    return Response.internalServerError(body: 'Failed to register.');
  }
}

/// `POST /auth/login`: 200 `AuthToken`, 400 invalid input, 401 wrong
/// username or password (deliberately the same response for both), 429
/// after too many failures for this IP and username.
Future<Response> loginHandler(
  Request request,
  Session db,
  AuthServices auth,
) async {
  try {
    final parsed = _parseCredentials(await request.readAsString());
    if (parsed.error != null) return Response.badRequest(body: parsed.error);
    final credentials = parsed.credentials!;

    final limitKey = '${_clientIp(request)}|${credentials.username}';
    final wait = auth.loginLimiter.retryAfter(limitKey);
    if (wait != null) return _tooManyRequests(wait);
    // Counted before the bcrypt check, so parallel requests can't all slip
    // through; reset below if the login succeeds.
    auth.loginLimiter.record(limitKey);

    final rows = await db.execute(
      Sql.named(
        'SELECT id, password_hash FROM users '
        'WHERE lower(username) = @username',
      ),
      parameters: {'username': credentials.username},
    );
    final user = rows.isEmpty ? null : rows.first.toColumnMap();

    // For an unknown username, verify runs bcrypt against a dummy hash, so
    // both failure cases take the same time and give the same 401.
    final valid = await auth.passwords.verify(
      credentials.password,
      user?['password_hash'] as String?,
    );
    if (user == null || !valid) {
      return Response.unauthorized('Invalid username or password.');
    }

    auth.loginLimiter.reset(limitKey);
    final (:token, :expiresAt) = auth.tokens.issue(user['id'] as int);
    return Response.ok(
      jsonEncode({'token': token, 'expiresAt': expiresAt.toIso8601String()}),
      headers: {'Content-Type': 'application/json'},
    );
  } catch (e) {
    print('Error in loginHandler: $e');
    return Response.internalServerError(body: 'Failed to log in.');
  }
}

/// Parses and validates a `Credentials` body. The username is trimmed and
/// lowercased before validation, so "  Alice " and "alice" are one account.
({_Credentials? credentials, String? error}) _parseCredentials(String body) {
  final Object? json;
  try {
    json = jsonDecode(body);
  } on FormatException {
    return (credentials: null, error: 'Body must be JSON.');
  }
  if (json is! Map ||
      json['username'] is! String ||
      json['password'] is! String) {
    return (
      credentials: null,
      error: 'Fields "username" and "password" are required.',
    );
  }

  final username = (json['username'] as String).trim().toLowerCase();
  if (!_usernamePattern.hasMatch(username)) {
    return (
      credentials: null,
      error: 'Username must be 3-32 characters: a-z, 0-9, ".", "_" or "-".',
    );
  }

  final password = json['password'] as String;
  final passwordError = passwordLengthError(password);
  if (passwordError != null) {
    return (credentials: null, error: passwordError);
  }

  return (credentials: (username: username, password: password), error: null);
}

/// The TCP peer address. shelf_io puts the connection info into the request
/// context. Behind a reverse proxy this would be the proxy's address; the
/// app has none, so `X-Forwarded-For` is deliberately not trusted.
String _clientIp(Request request) {
  final info = request.context['shelf.io.connection_info'];
  return info is HttpConnectionInfo ? info.remoteAddress.address : 'unknown';
}

Response _tooManyRequests(Duration wait) => Response(
  429,
  body: 'Too many attempts. Try again later.',
  headers: {'Retry-After': '${retryAfterSeconds(wait)}'},
);
