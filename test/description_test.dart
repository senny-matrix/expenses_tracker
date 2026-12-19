import 'package:drift/native.dart';
import 'package:expense_tracker/data/expense_database.dart';
import 'package:expense_tracker/widgets/expenses.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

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
  testWidgets('a card with a description expands and collapses on demand', (
    WidgetTester tester,
  ) async {
    final database = ExpenseDatabase(NativeDatabase.memory());

    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(home: Expenses(database: database)),
      );
      await pumpUntilFound(tester, find.text('Cinema'));
    });

    // Seeded data: only "Cinema" has a description, so it gets the button.
    expect(find.byTooltip('Show description'), findsOneWidget);
    expect(find.text('Movie night with the family'), findsNothing);

    await tester.tap(find.byTooltip('Show description'));
    await tester.pumpAndSettle();

    expect(find.text('Movie night with the family'), findsOneWidget);
    expect(find.byTooltip('Hide description'), findsOneWidget);

    await tester.tap(find.byTooltip('Hide description'));
    await tester.pumpAndSettle();

    expect(find.text('Movie night with the family'), findsNothing);
    expect(find.byTooltip('Show description'), findsOneWidget);

    await tester.runAsync(() => database.close());
  });

  testWidgets('a description can be added from the edit form', (
    WidgetTester tester,
  ) async {
    final database = ExpenseDatabase(NativeDatabase.memory());

    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(home: Expenses(database: database)),
      );
      await pumpUntilFound(tester, find.text('Flutter Course'));
    });

    // "Flutter Course" starts with no description.
    expect(find.byTooltip('Show description'), findsOneWidget); // Cinema only

    // Open the edit form and type a description.
    await tester.tap(find.text('Flutter Course'));
    await tester.pumpAndSettle();

    final descriptionField = find.ancestor(
      of: find.text('Description (optional)'),
      matching: find.byType(TextField),
    );
    expect(descriptionField, findsOneWidget);

    await tester.enterText(descriptionField, 'Bought for the course');
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();

    // The stream updates the list: now two cards offer the expand button.
    await tester.runAsync(() async {
      await tester.pump();
    });
    await tester.pumpAndSettle();

    expect(find.byTooltip('Show description'), findsNWidgets(2));

    // Expand the first card (Flutter Course) to see the new description.
    await tester.tap(find.byTooltip('Show description').first);
    await tester.pumpAndSettle();

    expect(find.text('Bought for the course'), findsOneWidget);

    // And the database has it too.
    final rows = await tester.runAsync(database.loadExpenses);
    final updated = rows!.firstWhere((e) => e.title == 'Flutter Course');
    expect(updated.description, 'Bought for the course');

    await tester.pump(const Duration(seconds: 5)); // let the SnackBar expire
    await tester.runAsync(() => database.close());
  });
}
