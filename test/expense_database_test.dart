import 'package:drift/native.dart';
import 'package:expense_tracker/data/expense_database.dart';
import 'package:expense_tracker/models/expense.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late ExpenseDatabase db;

  setUp(() => db = ExpenseDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  test('seeds the two demo expenses on first creation', () async {
    final rows = await db.loadExpenses();

    expect(rows.map((e) => e.title), containsAll(['Flutter Course', 'Cinema']));
    expect(rows, hasLength(2));
  });

  test('updateExpense changes a row in place', () async {
    final before = await db.loadExpenses();
    final existing = before.firstWhere((e) => e.title == 'Flutter Course');

    await db.updateExpense(
      Expense(
        id: existing.id,
        title: 'Flutter Course (fixed)',
        amount: 25.5,
        date: DateTime(2026, 2, 3),
        category: Category.travel,
      ),
    );

    final after = await db.loadExpenses();
    // Still the same number of rows: an edit, not a duplicate.
    expect(after, hasLength(before.length));

    final updated = after.firstWhere((e) => e.id == existing.id);
    expect(updated.title, 'Flutter Course (fixed)');
    expect(updated.amount, 25.5);
    expect(updated.date, DateTime(2026, 2, 3));
    expect(updated.category, Category.travel);
  });

  test('importExpenses updates rows with a known id and adds new ones', () async {
    final existing = (await db.loadExpenses()).first;

    await db.importExpenses([
      Expense(
        id: existing.id,
        title: 'Renamed',
        amount: 1,
        date: DateTime(2026, 1, 1),
        category: Category.food,
      ),
      Expense(
        id: 'new-1',
        title: 'New',
        amount: 2,
        date: DateTime(2026, 1, 2),
        category: Category.travel,
      ),
    ]);

    final rows = await db.loadExpenses();
    expect(rows, hasLength(3));
    expect(rows.where((e) => e.id == existing.id).single.title, 'Renamed');
    expect(rows.where((e) => e.id == 'new-1').single.amount, 2);
  });
}
