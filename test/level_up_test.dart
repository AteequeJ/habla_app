import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habla/features/profile/data/profile_repository.dart';
import 'package:habla/features/profile/domain/cefr.dart';
import 'package:habla/features/profile/domain/profile.dart';
import 'package:habla/features/progress/domain/level_up.dart';
import 'package:habla/features/progress/presentation/level_up_card.dart';

LevelUp? rows(Cefr level, List<String> scenes, {int messages = 12, int corrected = 0}) => LevelUp.fromRows(
      level: level,
      sessions: [for (final s in scenes) {'scenario_id': s}],
      messages: [
        for (var i = 0; i < messages; i++)
          {
            'corrections': i < corrected ? [{'original': 'x'}] : (i.isEven ? <dynamic>[] : null),
          },
      ],
    );

class _FakeProfiles implements ProfileRepository {
  final calls = <String>[];

  @override
  Future<void> setLevel(String userId, Cefr level, {LevelSource source = LevelSource.self}) async =>
      calls.add('set ${level.code} source=${source.name}');

  @override
  Future<void> snoozeLevelUp(String userId) async => calls.add('snooze');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('needs three different scenes and under 25% corrected', () {
    expect(rows(Cefr.a1, ['a', 'b', 'c'])!.ready, isTrue);
    expect(rows(Cefr.a1, ['a', 'a', 'b'])!.ready, isFalse, reason: 'replays do not count twice');
    expect(rows(Cefr.a1, ['a', 'b', 'c'], corrected: 2)!.ready, isTrue);
    expect(rows(Cefr.a1, ['a', 'b', 'c'], corrected: 3)!.ready, isFalse, reason: 'exactly 25%');
    expect(rows(Cefr.a1, ['a', 'b', 'c'], messages: 0)!.ready, isFalse);
  });

  test('offers the next level, and nothing above C2', () {
    expect(rows(Cefr.b2, [])!.next, Cefr.c1);
    expect(rows(Cefr.c2, ['a', 'b', 'c']), isNull);
  });

  test('counts from the later of the level change and "not yet"', () {
    DateTime? since(String? changed, String? snoozed) => Profile.fromJson({
          'user_id': 'u',
          'cefr_level': 'A1',
          'level_updated_at': changed,
          'level_up_snoozed_at': snoozed,
        }).levelUpSince;
    expect(since(null, null), isNull);
    expect(since('2026-12-01T00:00:00Z', '2026-12-05T00:00:00Z'), DateTime.utc(2026, 12, 5));
    expect(since('2026-12-09T00:00:00Z', '2026-12-05T00:00:00Z'), DateTime.utc(2026, 12, 9));
  });

  Future<_FakeProfiles> pump(WidgetTester tester, LevelUp levelUp) async {
    final profiles = _FakeProfiles();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUserIdProvider.overrideWithValue('u'),
          profileRepositoryProvider.overrideWithValue(profiles),
          profileProvider.overrideWith((ref) async => null),
        ],
        child: MaterialApp(home: Scaffold(body: LevelUpCard(levelUp: levelUp))),
      ),
    );
    return profiles;
  }

  testWidgets('accepting moves up; "not yet" snoozes', (tester) async {
    final profiles = await pump(tester, rows(Cefr.a1, ['a', 'b', 'c'])!);
    await tester.tap(find.text('Not yet'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Move to A2'));
    await tester.pumpAndSettle();
    expect(profiles.calls, ['snooze', 'set A2 source=auto']);
  });

  testWidgets('shows what is left when not ready', (tester) async {
    await pump(tester, rows(Cefr.a1, ['a'])!);
    expect(find.text('1 of 3 different scenes completed at your level'), findsOneWidget);
    expect(find.text('Move to A2'), findsNothing);
  });
}
