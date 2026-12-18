import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'package:expense_tracker/models/expense.dart';

/// Local, on-device storage for expenses, backed by SQLite.
///
/// The database file lives in the app's private directory, so the data
/// survives restarts but is removed when the app is uninstalled.
class ExpenseDatabase {
  static const _fileName = 'expenses.db';
  static const _table = 'expenses';
  static const _version = 1;

  Database? _db;

  /// Opens the database on first use and reuses it afterwards.
  Future<Database> get _database async {
    final existing = _db;
    if (existing != null) {
      return existing;
    }

    final path = p.join(await getDatabasesPath(), _fileName);
    final db = await openDatabase(path, version: _version, onCreate: _onCreate);
    _db = db;
    return db;
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $_table (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        amount REAL NOT NULL,
        date TEXT NOT NULL,
        category TEXT NOT NULL
      )
    ''');

    // Seed the demo expenses the first time the app runs. They are only
    // inserted once, so deleting them afterwards sticks.
    final now = DateTime.now();
    for (final expense in [
      Expense(
        title: 'Flutter Course',
        amount: 19.99,
        date: now,
        category: Category.work,
      ),
      Expense(
        title: 'Cinema',
        amount: 15.00,
        date: now,
        category: Category.leisure,
      ),
    ]) {
      await db.insert(_table, expense.toMap());
    }
  }

  /// All stored expenses, in the order they were saved.
  Future<List<Expense>> loadExpenses() async {
    final db = await _database;
    // Add `orderBy: 'date DESC'` if you would rather show newest first.
    final rows = await db.query(_table);
    return rows.map(Expense.fromMap).toList();
  }

  /// Inserts a new expense, or replaces it if the id already exists.
  Future<void> insertExpense(Expense expense) async {
    final db = await _database;
    await db.insert(
      _table,
      expense.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteExpense(Expense expense) async {
    final db = await _database;
    await db.delete(_table, where: 'id = ?', whereArgs: [expense.id]);
  }
}
