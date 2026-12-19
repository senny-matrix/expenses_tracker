import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:expense_tracker/data/expense_database.dart';
import 'package:expense_tracker/models/expense.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Every test opens its own in-memory database, and the migration test
  // opens a second one while the shared one exists. Drift warns about that
  // by default in debug builds - harmless for these isolated databases.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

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

  test('the description is optional and survives insert and update', () async {
    await db.insertExpense(
      Expense(
        id: 'd-1',
        title: 'Lunch',
        amount: 5,
        date: DateTime(2026, 5, 1),
        category: Category.food,
        description: 'With Mary at the corner cafe',
      ),
    );

    var rows = await db.loadExpenses();
    expect(
      rows.firstWhere((e) => e.id == 'd-1').description,
      'With Mary at the corner cafe',
    );

    // Editing with no description clears the column.
    await db.updateExpense(
      Expense(
        id: 'd-1',
        title: 'Lunch',
        amount: 5,
        date: DateTime(2026, 5, 1),
        category: Category.food,
      ),
    );

    rows = await db.loadExpenses();
    expect(rows.firstWhere((e) => e.id == 'd-1').description, isNull);
  });

  test('migrates a version 1 database to version 2, keeping its rows', () async {
    // Build an old (version 1) database by hand: the expenses_table without
    // the description column, one row, and user_version = 1.
    final v1 = NativeDatabase.memory(
      setup: (raw) {
        raw.execute('''
          CREATE TABLE "expenses_table" (
            "id" TEXT NOT NULL,
            "title" TEXT NOT NULL,
            "amount" REAL NOT NULL,
            "date" INTEGER NOT NULL,
            "category" TEXT NOT NULL,
            PRIMARY KEY ("id")
          )
        ''');
        raw.execute(
          'INSERT INTO expenses_table (id, title, amount, date, category) '
          "VALUES ('old-1', 'Old expense', 12.5, 1750000000, 'food')",
        );
        raw.execute('PRAGMA user_version = 1;');
      },
    );

    final migrated = ExpenseDatabase(v1);
    addTearDown(migrated.close);

    final rows = await migrated.loadExpenses();

    // The old row survived the migration, with no description yet.
    expect(rows, hasLength(1));
    expect(rows.single.title, 'Old expense');
    expect(rows.single.amount, 12.5);
    expect(rows.single.description, isNull);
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
