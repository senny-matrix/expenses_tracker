// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:expense_tracker/data/expense_database.dart';
import 'package:expense_tracker/widgets/expenses.dart';

void main() {
  testWidgets('renders the expense tracker screen', (
    WidgetTester tester,
  ) async {
    // Drift can run against an in-memory SQLite database, so the test needs
    // no plugin and never touches the file system.
    final database = ExpenseDatabase(NativeDatabase.memory());

    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(home: Expenses(database: database)),
      );

      // The stream query is asynchronous, so pump until the seeded rows
      // arrive instead of guessing a delay.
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

    // Close inside runAsync: close() waits for the active stream query to
    // cancel, which never finishes in the fake-async test zone.
    await tester.runAsync(() => database.close());
  });
}
