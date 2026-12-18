import 'package:drift/native.dart';
import 'package:expense_tracker/data/expense_database.dart';
import 'package:expense_tracker/widgets/expenses.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the app bar menu offers CSV export and import', (
    WidgetTester tester,
  ) async {
    final database = ExpenseDatabase(NativeDatabase.memory());

    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(home: Expenses(database: database)),
      );
      for (var attempt = 0; attempt < 100; attempt++) {
        await tester.pump();
        if (find.text('Flutter Course').evaluate().isNotEmpty) {
          break;
        }
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });

    // Open the "Backup" overflow menu in the app bar.
    await tester.tap(find.byTooltip('Backup'));
    await tester.pumpAndSettle();

    expect(find.text('Export to CSV'), findsOneWidget);
    expect(find.text('Import from CSV'), findsOneWidget);

    // Close the menu again without choosing anything.
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    await tester.runAsync(() => database.close());
  });
}
