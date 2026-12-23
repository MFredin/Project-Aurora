import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

import 'package:aurora_reader/screens/activity/activity_screen.dart';

void main() {
  setUp(() async {
    await Hive.openBox('aurora_reader', bytes: Uint8List(0));
  });

  tearDown(() async {
    await Hive.close();
  });

  testWidgets('uses the saved daily goal and shows each number once',
      (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(500, 4000);
    addTearDown(t.view.reset);
    await Hive.box('aurora_reader').put('daily_goal_minutes', 45);
    await t.pumpWidget(
        const ProviderScope(child: MaterialApp(home: ActivityScreen())));
    await t.pumpAndSettle();

    expect(find.text('0 of 45 min'), findsOneWidget);
    expect(find.textContaining('streak'), findsOneWidget);
    expect(find.text('Night Owl'), findsNothing);
    await t.tap(find.text('Show all'));
    await t.pumpAndSettle();
    expect(find.text('Night Owl'), findsOneWidget);
  });
}
