import 'package:drift/native.dart';
import 'package:expense_tracker/data/expense_database.dart';
import 'package:expense_tracker/models/expense.dart';
import 'package:expense_tracker/widgets/expenses.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Pumps until [finder] finds something, or gives up.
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
  // Wednesday 18 November 2026, mid-afternoon. Pinning "now" keeps the
  // expectations stable whatever day the tests actually run on.
  final now = DateTime(2026, 11, 18, 15, 30);

  late ExpenseDatabase database;

  setUp(() async {
    database = ExpenseDatabase(NativeDatabase.memory());
    // One expense per period, plus one earlier in the same week.
    final samples = [
      ('Today Coffee', DateTime(2026, 11, 18, 9)),
      ('Monday Lunch', DateTime(2026, 11, 16, 12)),
      ('Earlier This Month', DateTime(2026, 11, 5)),
      ('Earlier This Year', DateTime(2026, 2, 14)),
      ('Last Year', DateTime(2025, 12, 31)),
      ('Picked Day', DateTime(2026, 11, 15, 10)),
    ];
    for (final (title, date) in samples) {
      await database.insertExpense(
        Expense(title: title, amount: 10, date: date, category: Category.food),
      );
    }
    // The seeded demo rows are dated "now" (today), which only adds noise.
    for (final expense in await database.loadExpenses()) {
      if (expense.title == 'Flutter Course' || expense.title == 'Cinema') {
        await database.deleteExpense(expense);
      }
    }
  });

  /// Closes the database inside the test body. Closing it in [tearDown]
  /// would run after flutter_test's "no pending timers" check, and the open
  /// Drift stream query keeps a timer alive, failing the test.
  Future<void> closeDatabase(WidgetTester tester) {
    return tester.runAsync(() => database.close());
  }

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          home: Expenses(database: database, now: now),
        ),
      );
      await pumpUntilFound(tester, find.text('Today Coffee'));
    });
    await tester.pumpAndSettle();
  }

  Finder chipLabel(String label) => find.widgetWithText(ChoiceChip, label);

  testWidgets('all six filter chips are shown and "All" is selected first', (
    WidgetTester tester,
  ) async {
    await pumpApp(tester);

    for (final label in [
      'All',
      'Today',
      'This week',
      'This month',
      'This year',
      'Pick date',
    ]) {
      expect(chipLabel(label), findsOneWidget, reason: label);
    }

    expect(tester.widget<ChoiceChip>(chipLabel('All')).selected, isTrue);
    expect(tester.widget<ChoiceChip>(chipLabel('Today')).selected, isFalse);

    // Unfiltered: the expenses at the top of the list are shown. (The list is
    // lazily built, so rows further down only exist once scrolled to.)
    expect(find.text('Today Coffee'), findsOneWidget);
    expect(find.text('Monday Lunch'), findsOneWidget);

    await closeDatabase(tester);
  });

  testWidgets('tapping a chip narrows the list to that period', (
    WidgetTester tester,
  ) async {
    await pumpApp(tester);

    // Today: only today's expense.
    await tester.tap(chipLabel('Today'));
    await tester.pumpAndSettle();
    expect(tester.widget<ChoiceChip>(chipLabel('Today')).selected, isTrue);
    expect(find.text('Today Coffee'), findsOneWidget);
    expect(find.text('Monday Lunch'), findsNothing);
    expect(find.text('Last Year'), findsNothing);

    // This week: Monday and today (week starts Monday 16 Nov).
    await tester.tap(chipLabel('This week'));
    await tester.pumpAndSettle();
    expect(find.text('Today Coffee'), findsOneWidget);
    expect(find.text('Monday Lunch'), findsOneWidget);
    expect(find.text('Earlier This Month'), findsNothing);

    // This month: everything in November.
    await tester.tap(chipLabel('This month'));
    await tester.pumpAndSettle();
    expect(find.text('Today Coffee'), findsOneWidget);
    expect(find.text('Monday Lunch'), findsOneWidget);
    expect(find.text('Earlier This Month'), findsOneWidget);
    expect(find.text('Earlier This Year'), findsNothing);
    expect(find.text('Last Year'), findsNothing);

    // This year: everything in 2026, so the December 2025 row is gone.
    await tester.tap(chipLabel('This year'));
    await tester.pumpAndSettle();
    expect(find.text('Earlier This Year'), findsOneWidget);
    expect(find.text('Last Year'), findsNothing);

    // Back to All: the unfiltered list returns.
    await tester.tap(chipLabel('All'));
    await tester.pumpAndSettle();
    expect(find.text('Earlier This Month'), findsOneWidget);

    await closeDatabase(tester);
  });

  testWidgets('a filter with no matching expenses shows an empty message', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(() async {
      // Only an expense from last year exists.
      for (final expense in await database.loadExpenses()) {
        await database.deleteExpense(expense);
      }
      await database.insertExpense(
        Expense(
          title: 'Old Receipt',
          amount: 5,
          date: DateTime(2025, 1, 10),
          category: Category.leisure,
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Expenses(database: database, now: now),
        ),
      );
      await pumpUntilFound(tester, find.text('Old Receipt'));
    });
    await tester.pumpAndSettle();

    await tester.tap(chipLabel('Today'));
    await tester.pumpAndSettle();

    expect(find.text('Old Receipt'), findsNothing);
    expect(find.text('No expenses found for today.'), findsOneWidget);

    // The filter is only a view: the expense is still in the database.
    final stored = await tester.runAsync(database.loadExpenses);
    expect(stored!.map((e) => e.title), ['Old Receipt']);

    await closeDatabase(tester);
  });

  testWidgets('picking a particular date shows only that day\'s expenses', (
    WidgetTester tester,
  ) async {
    await pumpApp(tester);

    // Open the date picker from the "Pick date" chip.
    await tester.tap(chipLabel('Pick date'));
    await tester.pumpAndSettle();

    expect(find.text('Select expense date'), findsOneWidget);

    // The picker opens on the pinned "today" (18 Nov 2026), so "15" in the
    // grid means 15 November 2026.
    await tester.tap(find.text('15'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    // The chip now carries the chosen date and is selected.
    expect(chipLabel('Nov 15, 2026'), findsOneWidget);
    expect(
      tester.widget<ChoiceChip>(chipLabel('Nov 15, 2026')).selected,
      isTrue,
    );

    // Only the expense from that day is listed.
    expect(find.text('Picked Day'), findsOneWidget);
    expect(find.text('Today Coffee'), findsNothing);
    expect(find.text('Last Year'), findsNothing);

    await closeDatabase(tester);
  });

  testWidgets('cancelling the date picker keeps the current filter', (
    WidgetTester tester,
  ) async {
    await pumpApp(tester);

    await tester.tap(chipLabel('Today'));
    await tester.pumpAndSettle();

    await tester.tap(chipLabel('Pick date'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(tester.widget<ChoiceChip>(chipLabel('Today')).selected, isTrue);
    expect(chipLabel('Pick date'), findsOneWidget);
    expect(find.text('Today Coffee'), findsOneWidget);
    expect(find.text('Monday Lunch'), findsNothing);

    await closeDatabase(tester);
  });
}
