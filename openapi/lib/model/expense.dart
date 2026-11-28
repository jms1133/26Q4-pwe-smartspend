//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of openapi.api;

class Expense {
  /// Returns a new [Expense] instance.
  Expense({
    required this.title,
    required this.category,
    required this.amount,
    this.description,
    this.subcategory,
    this.verdict,
    required this.id,
    required this.timestamp,
  });

  String title;

  /// The expense category as free text. No longer enum-constrained: categories are managed as data (see the /categories endpoints) so the AI (or user) can introduce new ones. On create/update the server find-or-creates the matching category (case-insensitive). 
  String category;

  double amount;

  ///
  /// Please note: This property should have been non-nullable! Since the specification file
  /// does not include a default value (using the "default:" property), however, the generated
  /// source code must fall back to having a nullable type.
  /// Consider adding a "default:" property in the specification file to hide this note.
  ///
  String? description;

  /// Optional free-text secondary tag for expenses that span two categories (e.g. \"Hundehaftpflichtversicherung\" is insurance but also pet-related). Not enum-constrained on purpose — revisit if this needs structure later. 
  ///
  /// Please note: This property should have been non-nullable! Since the specification file
  /// does not include a default value (using the "default:" property), however, the generated
  /// source code must fall back to having a nullable type.
  /// Consider adding a "default:" property in the specification file to hide this note.
  ///
  String? subcategory;

  /// Pfennig Fuchser's rating of the spending decision, set by /classify in the same AI call as the comment: -2 wasteful, -1 questionable, 0 neutral, +1 reasonable, +2 sensible. Absent for manually entered expenses. The server rejects values outside -2..2 and non-integers with 400. PUT /expenses/{id} is a full replacement, also for this field: a missing or null verdict clears the stored one. To keep the verdict when editing, the client sends the stored value back unchanged (unless the expense was classified again). 
  ///
  /// Minimum value: -2
  /// Maximum value: 2
  ///
  /// Please note: This property should have been non-nullable! Since the specification file
  /// does not include a default value (using the "default:" property), however, the generated
  /// source code must fall back to having a nullable type.
  /// Consider adding a "default:" property in the specification file to hide this note.
  ///
  int? verdict;

  int id;

  DateTime timestamp;

  @override
  bool operator ==(Object other) => identical(this, other) || other is Expense &&
    other.title == title &&
    other.category == category &&
    other.amount == amount &&
    other.description == description &&
    other.subcategory == subcategory &&
    other.verdict == verdict &&
    other.id == id &&
    other.timestamp == timestamp;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (title.hashCode) +
    (category.hashCode) +
    (amount.hashCode) +
    (description == null ? 0 : description!.hashCode) +
    (subcategory == null ? 0 : subcategory!.hashCode) +
    (verdict == null ? 0 : verdict!.hashCode) +
    (id.hashCode) +
    (timestamp.hashCode);

  @override
  String toString() => 'Expense[title=$title, category=$category, amount=$amount, description=$description, subcategory=$subcategory, verdict=$verdict, id=$id, timestamp=$timestamp]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
      json[r'title'] = this.title;
      json[r'category'] = this.category;
      json[r'amount'] = this.amount;
    if (this.description != null) {
      json[r'description'] = this.description;
    } else {
      json[r'description'] = null;
    }
    if (this.subcategory != null) {
      json[r'subcategory'] = this.subcategory;
    } else {
      json[r'subcategory'] = null;
    }
    if (this.verdict != null) {
      json[r'verdict'] = this.verdict;
    } else {
      json[r'verdict'] = null;
    }
      json[r'id'] = this.id;
      json[r'timestamp'] = this.timestamp.toUtc().toIso8601String();
    return json;
  }

  /// Returns a new [Expense] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static Expense? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        requiredKeys.forEach((key) {
          assert(json.containsKey(key), 'Required key "Expense[$key]" is missing from JSON.');
          assert(json[key] != null, 'Required key "Expense[$key]" has a null value in JSON.');
        });
        return true;
      }());

      return Expense(
        title: mapValueOfType<String>(json, r'title')!,
        category: mapValueOfType<String>(json, r'category')!,
        amount: mapValueOfType<double>(json, r'amount')!,
        description: mapValueOfType<String>(json, r'description'),
        subcategory: mapValueOfType<String>(json, r'subcategory'),
        verdict: mapValueOfType<int>(json, r'verdict'),
        id: mapValueOfType<int>(json, r'id')!,
        timestamp: mapDateTime(json, r'timestamp', r'')!,
      );
    }
    return null;
  }

  static List<Expense> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <Expense>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = Expense.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, Expense> mapFromJson(dynamic json) {
    final map = <String, Expense>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = Expense.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of Expense-objects as value to a dart map
  static Map<String, List<Expense>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<Expense>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = Expense.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'title',
    'category',
    'amount',
    'id',
    'timestamp',
  };
}

