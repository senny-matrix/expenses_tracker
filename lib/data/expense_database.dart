import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'package:expense_tracker/models/expense.dart';

part 'expense_database.g.dart';

/// Drift's description of the `expenses` table.
///
/// At build time Drift reads this class and generates:
///  - an `expensesTable` table accessor on the database
///  - an [ExpenseRow] data class (one object per row)
///  - an [ExpensesTableCompanion] class used for inserts and updates
@DataClassName('ExpenseRow')
class ExpensesTable extends Table {
  TextColumn get id => text()();
  TextColumn get title => text().withLength(min: 1, max: 50)();
  RealColumn get amount => real()();
  DateTimeColumn get date => dateTime()();

  /// Stores the enum by name (`food`, `travel`, ...) and reads it back
  /// as a [Category].
  TextColumn get category => textEnum<Category>()();

  /// Optional, so it is nullable in SQL and may be null in Dart.
  TextColumn get description => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DriftDatabase(tables: [ExpensesTable])
class ExpenseDatabase extends _$ExpenseDatabase {
  /// Pass a [QueryExecutor] in tests to use an in-memory database.
  /// In the app the default opens `expenses.sqlite` in the app folder.
  ExpenseDatabase([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: 'expenses'));

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator migrator) async {
      await migrator.createAll();
      await _seedDemoExpenses();
    },
    // Runs on an existing database whose version is lower than
    // schemaVersion, so phones that already have expenses keep them.
    onUpgrade: (Migrator migrator, int from, int to) async {
      if (from < 2) {
        // Version 2 added the optional description column.
        await migrator.addColumn(expensesTable, expensesTable.description);
      }
    },
  );

  /// Seeds the demo expenses the first time the database is created.
  Future<void> _seedDemoExpenses() async {
    final now = DateTime.now();
    await batch((batch) {
      batch.insertAll(expensesTable, [
        ExpensesTableCompanion.insert(
          id: uuid.v4(),
          title: 'Flutter Course',
          amount: 19.99,
          date: now,
          category: Category.work,
        ),
        ExpensesTableCompanion.insert(
          id: uuid.v4(),
          title: 'Cinema',
          amount: 15.00,
          date: now,
          category: Category.leisure,
          description: const Value('Movie night with the family'),
        ),
      ]);
    });
  }

  /// READ: every expense, re-emitted whenever the table changes.
  Stream<List<Expense>> watchExpenses() {
    return select(expensesTable).watch().map(
      (rows) => rows.map(_toModel).toList(),
    );
  }

  /// READ: a one-shot query.
  Future<List<Expense>> loadExpenses() async {
    final rows = await select(expensesTable).get();
    return rows.map(_toModel).toList();
  }

  /// CREATE: insert an expense, replacing any row with the same id.
  Future<void> insertExpense(Expense expense) {
    return into(expensesTable).insert(
      ExpensesTableCompanion(
        id: Value(expense.id),
        title: Value(expense.title),
        amount: Value(expense.amount),
        date: Value(expense.date),
        category: Value(expense.category),
        description: Value(expense.description),
      ),
      mode: InsertMode.insertOrReplace,
    );
  }

  /// UPDATE: overwrite the editable fields of the row with this id.
  ///
  /// Unlike [insertExpense], this leaves the id alone and only changes the
  /// columns shown in the form.
  Future<void> updateExpense(Expense expense) {
    return (update(expensesTable)..where((row) => row.id.equals(expense.id)))
        .write(
          ExpensesTableCompanion(
            title: Value(expense.title),
            amount: Value(expense.amount),
            date: Value(expense.date),
            category: Value(expense.category),
            description: Value(expense.description),
          ),
        );
  }

  /// CREATE (bulk): insert many expenses, replacing rows with the same id.
  ///
  /// Used when importing a CSV backup: rows already in the database are
  /// updated, rows that are not are added. Everything happens in one
  /// transaction.
  Future<void> importExpenses(List<Expense> expenses) {
    return batch((batch) {
      batch.insertAll(
        expensesTable,
        [
          for (final expense in expenses)
            ExpensesTableCompanion(
              id: Value(expense.id),
              title: Value(expense.title),
              amount: Value(expense.amount),
              date: Value(expense.date),
              category: Value(expense.category),
              description: Value(expense.description),
            ),
        ],
        mode: InsertMode.insertOrReplace,
      );
    });
  }

  /// DELETE: remove the row whose id matches.
  Future<void> deleteExpense(Expense expense) {
    return (delete(expensesTable)..where((row) => row.id.equals(expense.id))).go();
  }

  Expense _toModel(ExpenseRow row) {
    return Expense(
      id: row.id,
      title: row.title,
      amount: row.amount,
      date: row.date,
      category: row.category,
      description: row.description,
    );
  }
}
