// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:expense_tracker/widgets/expenses.dart';

void main() {
  // Widget tests run on the host computer, which has no SQLite plugin.
  // The ffi factory gives the test process a real SQLite engine instead.
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    // Start every test with a fresh database file.
    final dir = await databaseFactory.getDatabasesPath();
    await databaseFactory.deleteDatabase(p.join(dir, 'expenses.db'));
  });

  testWidgets('renders the expense tracker screen', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(const MaterialApp(home: Expenses()));

      // Expenses are loaded from SQLite asynchronously, so pump until the
      // seeded rows have arrived instead of guessing a delay.
      for (var attempt = 0; attempt < 100; attempt++) {
        await tester.pump();
        if (find.text('Flutter Course').evaluate().isNotEmpty) {
          break;
        }
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });

    // The app bar title should be present.
    expect(find.text('MicroSkills Expense Tracker'), findsOneWidget);

    // The two seeded expenses should be loaded from the database.
    expect(find.text('Flutter Course'), findsOneWidget);
    expect(find.text('Cinema'), findsOneWidget);
  });
}
