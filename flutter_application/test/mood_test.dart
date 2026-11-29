import 'package:flutter_application_1/models/mood.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('moodFromVerdicts', () {
    test('no verdicts is neutral', () {
      expect(moodFromVerdicts(const []), Mood.neutral);
    });

    test('each of the five states', () {
      expect(moodFromVerdicts(const [-2, -2]), Mood.despairing);
      expect(moodFromVerdicts(const [-1, -1]), Mood.grumpy);
      expect(moodFromVerdicts(const [0, 0]), Mood.neutral);
      expect(moodFromVerdicts(const [1, 1]), Mood.content);
      expect(moodFromVerdicts(const [2, 2]), Mood.proud);
    });

    // Averages written as sum / n; every list below is ≤ 10 long.
    group('boundaries', () {
      test('-1.2 exactly is despairing, -1.1 is grumpy', () {
        expect(moodFromVerdicts(const [-2, -2, -1, -1, 0]), Mood.despairing);
        expect(
          moodFromVerdicts(const [-2, -2, -1, -1, -1, -1, -1, -1, -1, 0]),
          Mood.grumpy,
        );
      });

      test('-1.3 is despairing', () {
        expect(
          moodFromVerdicts(const [-2, -2, -2, -1, -1, -1, -1, -1, -1, -1]),
          Mood.despairing,
        );
      });

      test('-0.4 exactly is neutral, -0.5 is grumpy', () {
        expect(moodFromVerdicts(const [-1, -1, 0, 0, 0]), Mood.neutral);
        expect(moodFromVerdicts(const [-1, 0]), Mood.grumpy);
      });

      test('-0.3 is neutral', () {
        expect(
          moodFromVerdicts(const [-1, -1, -1, 0, 0, 0, 0, 0, 0, 0]),
          Mood.neutral,
        );
      });

      test('0.4 exactly is neutral, 0.5 is content', () {
        expect(moodFromVerdicts(const [1, 1, 0, 0, 0]), Mood.neutral);
        expect(moodFromVerdicts(const [1, 0]), Mood.content);
      });

      test('0.3 is neutral', () {
        expect(
          moodFromVerdicts(const [1, 1, 1, 0, 0, 0, 0, 0, 0, 0]),
          Mood.neutral,
        );
      });

      test('1.2 exactly is proud, 1.1 is content', () {
        expect(moodFromVerdicts(const [2, 2, 1, 1, 0]), Mood.proud);
        expect(
          moodFromVerdicts(const [2, 2, 1, 1, 1, 1, 1, 1, 1, 0]),
          Mood.content,
        );
      });

      test('1.3 is proud', () {
        expect(
          moodFromVerdicts(const [2, 2, 2, 1, 1, 1, 1, 1, 1, 1]),
          Mood.proud,
        );
      });
    });

    // Divided by 10 instead of n, each of these would land in neutral.
    test('fewer than 10 averages over the verdicts that exist', () {
      expect(moodFromVerdicts(const [-2]), Mood.despairing);
      expect(moodFromVerdicts(const [-1]), Mood.grumpy);
      expect(moodFromVerdicts(const [1]), Mood.content);
      expect(moodFromVerdicts(const [2, 2, 2]), Mood.proud);
    });

    test('only the newest 10 count', () {
      final verdicts = [...List.filled(10, 2), ...List.filled(30, -2)];
      expect(moodFromVerdicts(verdicts), Mood.proud);
    });
  });

  group('moodForVerdict', () {
    test('each of the five levels', () {
      expect(moodForVerdict(-2), Mood.despairing);
      expect(moodForVerdict(-1), Mood.grumpy);
      expect(moodForVerdict(0), Mood.neutral);
      expect(moodForVerdict(1), Mood.content);
      expect(moodForVerdict(2), Mood.proud);
    });

    test('values outside -2..2 are clamped', () {
      expect(moodForVerdict(-7), Mood.despairing);
      expect(moodForVerdict(3), Mood.proud);
    });
  });
}
