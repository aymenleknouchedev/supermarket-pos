// Kept apart: widget tests replace the HTTP client the updater tests need.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supermarket_pos/app.dart';
import 'package:supermarket_pos/data/db.dart';
import 'package:supermarket_pos/state/pos.dart';
import 'package:supermarket_pos/update/updater.dart';

void main() {
  testWidgets('the update screen covers selling and the menu offers a check', (tester) async {
    tester.view.physicalSize = const Size(1024, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final pos = Pos(Db.memory());
    final u = Updater(dir: Directory('unused'), current: 4, launch: (_) async {});
    await tester.pumpWidget(PosApp(pos, updater: u));
    await tester.tap(find.text('المزيد'));
    await tester.pumpAndSettle();
    expect(find.text('البحث عن تحديث'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    u
      ..ready = 5
      ..attempts = 2;
    await tester.pump(const Duration(seconds: 6));
    expect(find.text('تحديث الآن'), findsOneWidget);
    await tester.tap(find.text('متابعة البيع مؤقتاً'));
    await tester.pumpAndSettle();
    expect(find.text('تحديث الآن'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    pos.db.close();
  });
}
