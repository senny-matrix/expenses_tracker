import 'package:drift/native.dart';
import 'package:expense_tracker/data/expense_database.dart';
import 'package:expense_tracker/widgets/expenses.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Pumps until [finder] finds something, or gives up. Keeps the tests free
/// of guessed delays.
Future<void> pumpUntilFound(WidgetTester tester, Finder finder) async {
  for (var attempt = 0; attempt < 100; attempt++) {
    await tester.pump();
    if (finder.evaluate().isNotEmpty) {
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
}

void main() {
  testWidgets('tapping an expense opens a prefilled form and saves the edit', (
    WidgetTester tester,
  ) async {
    final database = ExpenseDatabase(NativeDatabase.memory());

    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(home: Expenses(database: database)),
      );
      await pumpUntilFound(tester, find.text('Flutter Course'));
    });

    final before = await tester.runAsync(database.loadExpenses);
    final original = before!.firstWhere((e) => e.title == 'Flutter Course');

    // 1. Tap the card to open the edit form.
    await tester.tap(find.text('Flutter Course'));
    await tester.pumpAndSettle();

    // 2. The form is in edit mode and prefilled with the current values.
    expect(find.text('Edit Expense'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Flutter Course'), findsOneWidget);
    expect(find.widgetWithText(TextField, '19.99'), findsOneWidget);
    expect(find.text('Save Changes'), findsOneWidget);

    // 3. Change the title and the amount, then save.
    await tester.enterText(
      find.widgetWithText(TextField, 'Flutter Course'),
      'Flutter Course (fixed)',
    );
    await tester.enterText(
      find.widgetWithText(TextField, '19.99'),
      '42.50',
    );
    await tester.tap(find.text('Save Changes'));
    // Let the bottom sheet finish its exit animation.
    await tester.pumpAndSettle();

    // 4. The stream then pushes the update to the list.
    await tester.runAsync(() async {
      await pumpUntilFound(tester, find.text('Flutter Course (fixed)'));
    });
    await tester.pumpAndSettle();

    expect(find.text('Flutter Course'), findsNothing);
    expect(find.text('Flutter Course (fixed)'), findsOneWidget);
    expect(find.text('TZS 42.50'), findsOneWidget);

    // 5. The database row was updated in place - same id, same row count.
    final after = await tester.runAsync(database.loadExpenses);
    expect(after, hasLength(before.length));

    final updated = after!.firstWhere((e) => e.id == original.id);
    expect(updated.title, 'Flutter Course (fixed)');
    expect(updated.amount, 42.50);

    // Let the "updated" SnackBar timer expire so the test ends cleanly.
    await tester.pump(const Duration(seconds: 5));

    await tester.runAsync(() => database.close());
  });
}
