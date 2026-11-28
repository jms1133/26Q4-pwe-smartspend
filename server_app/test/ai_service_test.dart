import 'package:server_app/services/ai_service.dart';
import 'package:test/test.dart';

void main() {
  group('AiService.parseExpenseJson', () {
    test('parses a clean JSON object', () {
      final input = AiService.parseExpenseJson(
        '{"title": "Cinema", "category": "entertainment", "amount": 15}',
      );
      expect(input.title, 'Cinema');
      expect(input.category, 'entertainment');
      expect(input.amount, 15.0);
    });

    test('extracts JSON embedded in prose / code fences', () {
      final raw = '''
Here is the parsed expense:
```json
{"title": "Groceries", "category": "food", "amount": 42.5}
```
Hope that helps!
''';
      final input = AiService.parseExpenseJson(raw);
      expect(input.title, 'Groceries');
      expect(input.category, 'food');
      expect(input.amount, 42.5);
    });

    test('keeps a non-seed category as free text', () {
      final input = AiService.parseExpenseJson(
        '{"title": "Mystery", "category": "banana", "amount": 7}',
      );
      expect(input.category, 'banana');
    });

    test('parses an optional subcategory', () {
      final input = AiService.parseExpenseJson(
        '{"title": "Casino night", "category": "entertainment", '
        '"amount": 50, "subcategory": "gambling"}',
      );
      expect(input.category, 'entertainment');
      expect(input.subcategory, 'gambling');
    });

    test('leaves subcategory null when absent', () {
      final input = AiService.parseExpenseJson(
        '{"title": "Cinema", "category": "entertainment", "amount": 15}',
      );
      expect(input.subcategory, isNull);
    });

    test('normalizes an empty/whitespace subcategory to null', () {
      final input = AiService.parseExpenseJson(
        '{"title": "Cinema", "category": "entertainment", '
        '"amount": 15, "subcategory": "   "}',
      );
      expect(input.subcategory, isNull);
    });

    test('parses the fun description (KI-Kommentar)', () {
      final input = AiService.parseExpenseJson(
        '{"title": "Tequila", "category": "entertainment", "amount": 50, '
        '"description": "I hope those 50€ get split across all your friends!"}',
      );
      expect(
        input.description,
        'I hope those 50€ get split across all your friends!',
      );
    });

    test('normalizes an empty/missing description to null', () {
      final absent = AiService.parseExpenseJson(
        '{"title": "Cinema", "category": "entertainment", "amount": 15}',
      );
      expect(absent.description, isNull);

      final blank = AiService.parseExpenseJson(
        '{"title": "Cinema", "category": "entertainment", '
        '"amount": 15, "description": "   "}',
      );
      expect(blank.description, isNull);
    });

    test('falls back to "other" when category is missing', () {
      final input = AiService.parseExpenseJson(
        '{"title": "Mystery", "amount": 7}',
      );
      expect(input.category, 'other');
    });

    test('parses a string amount with a comma decimal separator', () {
      final input = AiService.parseExpenseJson(
        '{"title": "Bus", "category": "transport", "amount": "3,50"}',
      );
      expect(input.amount, 3.5);
    });

    test('throws when no JSON object is present', () {
      expect(
        () => AiService.parseExpenseJson('I have no idea, sorry.'),
        throwsA(isA<AiServiceException>()),
      );
    });

    test('throws when title is missing', () {
      expect(
        () => AiService.parseExpenseJson('{"category": "food", "amount": 5}'),
        throwsA(isA<AiServiceException>()),
      );
    });

    test('throws when amount is missing or non-positive', () {
      expect(
        () => AiService.parseExpenseJson(
          '{"title": "Free", "category": "food", "amount": 0}',
        ),
        throwsA(isA<AiServiceException>()),
      );
      expect(
        () => AiService.parseExpenseJson(
          '{"title": "No amount", "category": "food"}',
        ),
        throwsA(isA<AiServiceException>()),
      );
    });
  });

  group('verdict parsing', () {
    /// Parses a valid expense whose `verdict` is the raw JSON [verdictJson],
    /// or has no `verdict` key if [verdictJson] is null.
    int? verdictOf(String? verdictJson) => AiService.parseExpenseJson(
      '{"title": "Coffee", "category": "food", "amount": 4.5'
      '${verdictJson == null ? '' : ', "verdict": $verdictJson'}}',
    ).verdict;

    test('keeps every valid level from -2 to 2', () {
      for (final level in [-2, -1, 0, 1, 2]) {
        expect(verdictOf('$level'), level, reason: 'verdict $level');
      }
    });

    test('accepts a whole-number double such as 1.0 as an int', () {
      expect(verdictOf('1.0'), 1);
      expect(verdictOf('-2.0'), -2);
    });

    test('missing verdict becomes null', () {
      expect(verdictOf(null), isNull);
    });

    test('explicit null stays null', () {
      expect(verdictOf('null'), isNull);
    });

    test('out of range (3, -3, 99) becomes null', () {
      expect(verdictOf('3'), isNull);
      expect(verdictOf('-3'), isNull);
      expect(verdictOf('99'), isNull);
    });

    test('wrong type (string, fraction, bool, list) becomes null', () {
      expect(verdictOf('"2"'), isNull);
      expect(verdictOf('1.5'), isNull);
      expect(verdictOf('true'), isNull);
      expect(verdictOf('[1]'), isNull);
    });

    test('a bad verdict never makes the expense fail', () {
      final input = AiService.parseExpenseJson(
        '{"title": "Coffee", "category": "food", "amount": 4.5, '
        '"description": "Hm.", "verdict": "very bad"}',
      );
      expect(input.title, 'Coffee');
      expect(input.description, 'Hm.');
      expect(input.verdict, isNull);
    });

    test('parseVerdict rejects non-finite doubles', () {
      expect(AiService.parseVerdict(double.nan), isNull);
      expect(AiService.parseVerdict(double.infinity), isNull);
    });
  });

  group('classify prompt', () {
    final prompt = AiService.buildClassifyPrompt('15€ cinema', ['food']);

    test('speaks with the default persona, Pfennig Fuchser', () {
      expect(defaultPersona, same(pfennigFuchser));
      expect(personas, contains(pfennigFuchser));
      expect(prompt, startsWith(pfennigFuchser.voice));
      expect(prompt, contains('NEVER insulting'));
      expect(prompt, contains('SAME LANGUAGE'));
      expect(prompt, isNot(contains('witty financial advisor')));
    });

    test('asks for the verdict in the JSON shape', () {
      expect(prompt, contains('"verdict": integer'));
      expect(prompt, contains('from $minVerdict to $maxVerdict'));
    });

    test('has one few-shot example for every verdict level', () {
      for (var level = minVerdict; level <= maxVerdict; level++) {
        final examples = RegExp('"verdict": $level}').allMatches(prompt);
        expect(examples.length, 1, reason: 'example for verdict $level');
      }
    });

    test('forbids reusing the example wording, after the examples', () {
      const rule = 'never reuse their wording';
      expect(prompt, contains(rule));
      expect(
        prompt.indexOf(rule),
        greaterThan(prompt.lastIndexOf('"verdict": $maxVerdict}')),
      );
    });

    test('contains the user text and the known categories', () {
      expect(prompt, contains('User text: "15€ cinema"'));
      expect(prompt, contains('Existing categories are: food'));
    });

    test('uses another persona when one is passed', () {
      const other = Persona(id: 'test', name: 'Test', voice: 'You are Test.');
      final custom = AiService.buildClassifyPrompt(
        'x',
        const [],
        persona: other,
      );
      expect(custom, startsWith('You are Test.'));
      expect(custom, isNot(contains('Pfennig Fuchser')));
    });
  });
}
