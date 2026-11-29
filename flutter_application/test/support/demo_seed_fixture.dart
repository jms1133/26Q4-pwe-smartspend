import 'dart:convert';
import 'dart:io';

import 'package:flutter_application_1/app_services.dart';

import 'fake_backend.dart';

/// The seed data the server script writes (Steps 10 and 11). `flutter test`
/// runs in `flutter_application/`, so the path is relative to that.
const _seedFile = '../server_app/seed/demo_data.json';

/// The seed file's expenses per username, newest first as in the file.
final Map<String, List<Map<String, dynamic>>> seedUsers = () {
  final seed = jsonDecode(File(_seedFile).readAsStringSync()) as Map;
  return {
    for (final user in (seed['users'] as List).cast<Map<String, dynamic>>())
      user['username'] as String: (user['expenses'] as List)
          .cast<Map<String, dynamic>>(),
  };
}();

/// The seeding moment used by the tests: the presentation day, local time.
final seededAt = DateTime(2026, 12, 1, 9);

/// Same placement rule as `DemoData.timestampOf` in
/// `server_app/lib/seed/demo_seed.dart`: `daysAgo` counts back from the
/// seeding day; `monthsBack` + `day` counts back from the month of the
/// oldest `daysAgo` row in the file. Local time, sent as UTC.
DateTime seedTimestampOf(Map<String, dynamic> e, {DateTime? now}) {
  final at = now ?? seededAt;
  final oldestDaysAgo = [
    for (final expenses in seedUsers.values)
      for (final row in expenses)
        if (row['daysAgo'] case final int days) days,
  ].reduce((a, b) => a > b ? a : b);
  final oldestDay = DateTime(at.year, at.month, at.day - oldestDaysAgo);
  final [hour, minute] = (e['time'] as String)
      .split(':')
      .map(int.parse)
      .toList();
  final local = switch (e) {
    {'daysAgo': final int days} => DateTime(
      at.year,
      at.month,
      at.day - days,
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

/// Loads [username]'s seed expenses into [backend], logs in through
/// [services] and loads the expenses. They are added oldest first, the
/// reverse of the file and of the real API, so anything order-dependent
/// only comes out right if the provider sorts by time.
Future<void> loadSeedUserInto(
  FakeBackend backend,
  AppServices services,
  String username,
) async {
  backend.users[username] = '$username-password';
  for (final e in seedUsers[username]!.reversed) {
    backend.addExpense(
      username,
      e['title'] as String,
      (e['amount'] as num).toDouble(),
      verdict: e['verdict'] as int,
      description: e['description'] as String,
      timestamp: seedTimestampOf(e),
      category: e['category'] as String,
      subcategory: e['subcategory'] as String?,
    );
  }
  await services.auth.login(username, '$username-password');
  await services.expenses.loadExpenses();
}
