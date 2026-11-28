import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_application_1/app_services.dart';
import 'package:flutter_application_1/main.dart';
import 'package:flutter_application_1/models/mood.dart';
import 'package:flutter_application_1/theme/hamster_palette.dart';
import 'package:flutter_application_1/widgets/hamster_avatar.dart';
import 'package:flutter_application_1/widgets/mood_card.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_backend.dart';

void main() {
  Widget host(Widget child) => MaterialApp(home: Scaffold(body: child));

  Image imageOf(WidgetTester tester) =>
      tester.widget<Image>(find.byType(Image));

  String assetOf(WidgetTester tester) =>
      (imageOf(tester).image as AssetImage).assetName;

  group('HamsterAvatar', () {
    for (final mood in Mood.values) {
      testWidgets('${mood.name}: mapped asset and semantics label', (
        tester,
      ) async {
        await tester.pumpWidget(host(HamsterAvatar(mood: mood)));

        expect(assetOf(tester), hamsterAssets[mood]);
        expect(
          find.bySemanticsLabel(
            'Pfennig Fuchser, ${moodLabel(mood).toLowerCase()}',
          ),
          findsOneWidget,
        );
      });
    }

    test('every mood has its own existing file on the shared canvas', () {
      expect(hamsterAssets.keys, unorderedEquals(Mood.values));
      expect(hamsterAssets.values.toSet(), hasLength(Mood.values.length));
      for (final path in hamsterAssets.values) {
        expect(path, startsWith('assets/hamster/'));
        final bytes = File(path).readAsBytesSync();
        // PNG IHDR: width and height are big-endian at bytes 16 and 20.
        final header = ByteData.sublistView(bytes, 16, 24);
        expect(header.getUint32(0), hamsterGrid, reason: path);
        expect(header.getUint32(4), hamsterGrid, reason: path);
      }
    });

    testWidgets('pixel art is not smoothed', (tester) async {
      await tester.pumpWidget(host(const HamsterAvatar(mood: Mood.neutral)));

      expect(imageOf(tester).filterQuality, FilterQuality.none);
    });

    test('size snaps down to whole multiples of the grid', () {
      expect(
        const HamsterAvatar(mood: Mood.neutral, size: 100).snappedSize,
        100,
      );
      expect(
        const HamsterAvatar(mood: Mood.neutral, size: 250).snappedSize,
        200,
      );
      expect(
        const HamsterAvatar(mood: Mood.neutral, size: 40).snappedSize,
        100,
      );
    });
  });

  group('MoodCard', () {
    for (final mood in Mood.values) {
      testWidgets('${mood.name}: label, avatar and mood colour', (
        tester,
      ) async {
        await tester.pumpWidget(host(MoodCard(mood: mood, comment: 'Hm.')));
        await tester.pumpAndSettle();

        expect(find.text(moodLabel(mood)), findsOneWidget);
        expect(
          tester.widget<HamsterAvatar>(find.byType(HamsterAvatar)).mood,
          mood,
        );
        final box = tester.widget<AnimatedContainer>(
          find.byKey(const Key('mood-card')),
        );
        expect(
          (box.decoration as BoxDecoration).color,
          moodScheme(mood).primaryContainer,
        );
      });
    }

    testWidgets('shows the comment in the speech bubble', (tester) async {
      await tester.pumpWidget(
        host(const MoodCard(mood: Mood.proud, comment: 'Fast ohne Tränen.')),
      );

      expect(find.text('Fast ohne Tränen.'), findsOneWidget);
    });

    testWidgets('no or blank comment: his fixed line', (tester) async {
      await tester.pumpWidget(host(const MoodCard(mood: Mood.neutral)));
      expect(find.text(noCommentLine), findsOneWidget);

      await tester.pumpWidget(
        host(const MoodCard(mood: Mood.neutral, comment: '  ')),
      );
      expect(find.text(noCommentLine), findsOneWidget);
    });

    test('mood palettes avoid red and differ per mood', () {
      final seeds = moodSeeds.values.toSet();
      expect(seeds, hasLength(Mood.values.length));
      for (final seed in seeds) {
        expect(HSLColor.fromColor(seed).hue, inInclusiveRange(15, 150));
      }
    });
  });

  group('placement', () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend()..users['alice'] = 'correct-horse';
    });

    /// Same wiring as `main()`, with the fake backend plugged in.
    Future<void> startApp(WidgetTester tester) async {
      final services = AppServices.create(
        basePath: 'http://test',
        store: MemoryTokenStore(),
      );
      services.apiClient.client = backend.client;
      unawaited(services.auth.restore());
      await tester.pumpWidget(SmartSpendApp(services: services));
      await tester.pumpAndSettle();
    }

    Future<void> startLoggedIn(WidgetTester tester) async {
      await startApp(tester);
      await tester.enterText(find.byKey(const Key('username-field')), 'alice');
      await tester.enterText(
        find.byKey(const Key('password-field')),
        'correct-horse',
      );
      await tester.tap(find.byKey(const Key('submit-button')));
      await tester.pumpAndSettle();
    }

    testWidgets('login screen shows the neutral avatar above the title', (
      tester,
    ) async {
      await startApp(tester);

      final avatar = find.byKey(const Key('login-avatar'));
      expect(avatar, findsOneWidget);
      expect(tester.widget<HamsterAvatar>(avatar).mood, Mood.neutral);
      expect(
        tester.getTopLeft(avatar).dy,
        lessThan(tester.getTopLeft(find.text('Log in').first).dy),
      );
    });

    testWidgets('empty dashboard: neutral card and his empty-state line', (
      tester,
    ) async {
      await startLoggedIn(tester);

      expect(find.byType(MoodCard), findsOneWidget);
      expect(find.text(moodLabel(Mood.neutral)), findsOneWidget);
      expect(find.text(noCommentLine), findsOneWidget);
      expect(find.byKey(const Key('empty-dashboard')), findsOneWidget);
      expect(find.text(emptyDashboardLine), findsOneWidget);
    });

    testWidgets('dashboard card shows the mood and the newest comment', (
      tester,
    ) async {
      backend
        ..addExpense(
          'alice',
          'Casino',
          200,
          verdict: -2,
          description: 'Mein Taschenrechner weint.',
          timestamp: DateTime.utc(2026, 11, 27),
        )
        ..addExpense(
          'alice',
          'Lootbox',
          20,
          verdict: -2,
          description: 'Older comment',
          timestamp: DateTime.utc(2026, 11, 20),
        );
      await startLoggedIn(tester);

      expect(find.text(moodLabel(Mood.despairing)), findsOneWidget);
      expect(find.text('Mein Taschenrechner weint.'), findsOneWidget);
      expect(find.byKey(const Key('empty-dashboard')), findsNothing);
      expect(
        tester.getTopLeft(find.byType(MoodCard)).dy,
        lessThan(tester.getTopLeft(find.textContaining('Total:')).dy),
      );
    });
  });
}
