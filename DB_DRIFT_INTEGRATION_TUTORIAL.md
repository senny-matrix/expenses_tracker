# Saving Data with Drift

**A step-by-step tutorial for the Expense Tracker Flutter app**

---

## 1. What this tutorial is

You have already saved expenses with **sqflite**: raw SQL, a `toMap()` that
turns an object into a row, and a `fromMap()` that turns a row back.

This tutorial does the same job with **Drift**, an ORM (Object–Relational
Mapper) that writes most of that code for you.

By the end you will have:

- A **typed** database — the compiler catches mistakes in your queries
- Automatic **mapping** between Dart objects and table rows
- **Reactive** queries: when the data changes, the screen updates itself
- A local database on the phone, with no cloud and no internet permission

---

## 2. Before you start

- The Expense Tracker running (see the SQLite tutorial first)
- Flutter and Dart installed (`flutter --version` should work)
- About 40 minutes

Create the branch:

```bash
git checkout -b 39-drift
```

---

## 3. The big idea: what is Drift?

### The story so far

With sqflite you wrote, by hand:

1. the `CREATE TABLE` statement
2. `toMap()` and `fromMap()` for every model
3. the `?` placeholders and `whereArgs`
4. a `setState()` after every change so the screen refreshed

### What Drift changes

Drift swaps the *handwritten* part for a **description**:

```
You describe the table  →  Drift generates the SQL, the data classes,
                            the insert helpers, and the queries
```

You write one small Dart class that describes your table. Then a
**code generator** (a program that writes code for you) reads it and
produces a file called `expense_database.g.dart`.

| You write | Drift writes |
| --- | --- |
| `ExpensesTable` (what the table looks like) | `ExpenseRow` (a class holding one row) |
| | `ExpensesTableCompanion` (for inserts) |
| | `select`, `insert`, `delete` methods |
| The queries (e.g. "watch all expenses") | The SQL, typed and checked |

### Two new words

| Word | Meaning |
| --- | --- |
| **Generated code** | A file the tool writes for you. It has `.g.dart` in its name. Never edit it by hand — change the source and regenerate |
| **ORM** | An *Object–Relational Mapper*. Its job is to translate between Dart objects and database rows so you do not have to |

---

## 4. Step 1 — Add the packages

```bash
flutter pub add drift drift_flutter
flutter pub add --dev drift_dev build_runner
```

| Package | What it does |
| --- | --- |
| `drift` | The ORM itself — tables, queries, streams |
| `drift_flutter` | Opens the database file in the right folder on the phone |
| `drift_dev` *(dev)* | The code generator for Drift |
| `build_runner` *(dev)* | Runs the code generators (`dart run build_runner build`) |

If you are converting from the sqflite version, remove the old packages:

```bash
flutter pub remove sqflite path
flutter pub remove sqflite_common_ffi
```

`pubspec.yaml` now has:

```yaml
dependencies:
  drift: ^2.36.0
  drift_flutter: ^0.3.1

dev_dependencies:
  drift_dev: ^2.36.0
  build_runner: ^2.17.2
```

> **Why are two packages dev-only?** They run on your computer while you
> build the app. The phone never needs them.

---

## 5. Step 2 — Describe the table

Replace `lib/data/expense_database.dart` with this description. The
generated code is not written yet — we will run the generator in Step 4.

```dart
import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'package:expense_tracker/models/expense.dart';

part 'expense_database.g.dart';

@DataClassName('ExpenseRow')
class ExpensesTable extends Table {
  TextColumn get id => text()();
  TextColumn get title => text().withLength(min: 1, max: 50)();
  RealColumn get amount => real()();
  DateTimeColumn get date => dateTime()();

  TextColumn get category => textEnum<Category>()();

  @override
  Set<Column> get primaryKey => {id};
}
```

### Reading it from top to bottom

**`part 'expense_database.g.dart';`** — tells Dart that this file gets a
"part" filled in by the generator. The generator creates that file.

**`class ExpensesTable extends Table`** — one class per table. The class
name becomes the table name: `ExpensesTable` → `expenses_table`.

**Each getter is one column:**

| Getter | Column type in SQLite | Notes |
| --- | --- | --- |
| `text()()` | TEXT | The double `()` is not a typo — see below |
| `real()()` | REAL | Decimals |
| `dateTime()()` | INTEGER | Stored as a Unix timestamp |
| `textEnum<Category>()()` | TEXT | Stores the enum *name*, returns `Category` |

**Why the double `()`?** `text()` returns a builder; calling it again with
`()` finishes the column. So `text()()` means "a text column, with no
options". Options go between: `text().withLength(min: 1, max: 50)()`.

**`@DataClassName('ExpenseRow')`** — the class Drift generates for a row
would otherwise be called `Expense`, which clashes with our own `Expense`
model. This annotation renames it to `ExpenseRow`.

**`primaryKey => {id}`** — every row is identified by its id.

> **Watch out for the name `Expenses`.** If you name the table class
> `Expenses`, Drift generates an accessor called `expenses` on the
> database — and you already have a widget called `Expenses`. Naming the
> table `ExpensesTable` avoids the clash.

---

## 6. Step 3 — The database class

Still in `lib/data/expense_database.dart`, underneath the table:

```dart
@DriftDatabase(tables: [ExpensesTable])
class ExpenseDatabase extends _$ExpenseDatabase {
  ExpenseDatabase([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: 'expenses'));

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator migrator) async {
      await migrator.createAll();
      await _seedDemoExpenses();
    },
  );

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
        ),
      ]);
    });
  }
}
```

### What each piece means

**`extends _$ExpenseDatabase`** — the `$` class is generated. It holds the
generated machinery; your class adds your own methods.

**`driftDatabase(name: 'expenses')`** — opens `expenses.sqlite` in the
app's own folder on the phone. The optional `executor` argument lets tests
pass a different (in-memory) database — see Step 6.

**`schemaVersion => 1`** — the version of the table shape. Raise it when
you change a column and add an `onUpgrade` migration.

**`MigrationStrategy.onCreate`** — runs **once**, the first time the app
runs. `migrator.createAll()` writes the `CREATE TABLE` for you from the
`ExpensesTable` description.

**`batch.insertAll(...)`** — inserts several rows in one go. The two demo
expenses are seeded here, exactly like the sqflite version.

**`ExpensesTableCompanion.insert(...)`** — a *companion* is a helper
object for writing rows. `.insert` requires the columns that have no
default (here, all of them).

### Now the queries

Add these four methods inside `ExpenseDatabase`:

```dart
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
    ),
    mode: InsertMode.insertOrReplace,
  );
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
  );
}
```

### Four things to notice

**1. `select(expensesTable)`** — `expensesTable` is the generated accessor.
`select(...).get()` returns `Future<List<ExpenseRow>>`.

**2. `.watch()`** — this is the Drift super-power. Instead of a single
answer it returns a **Stream**: it sends a fresh list every time the table
changes. The screen can listen and redraw itself.

**3. `Value(...)`** — a companion field is either *present* or *absent*.
`Value(x)` means "set this column to x". (Absent columns are left alone.)

**4. `InsertMode.insertOrReplace`** — inserting an id that already exists
replaces the row. That is what makes **Undo** work: re-inserting the
deleted expense restores it exactly.

`_toModel` converts a generated `ExpenseRow` into our own `Expense` class,
so the rest of the app does not have to change.

---

## 7. Step 4 — Run the code generator

```bash
dart run build_runner build
```

You will see something like:

```
Built with build_runner/aot in 4s; wrote 11 outputs.
```

Two files appear next to the database:

- `lib/data/expense_database.g.dart` — the generated code
- `.dart_tool/build/...` — the generator's cache

> **Never edit a `.g.dart` file.** It is overwritten on every run. If you
> need different behaviour, change the source class and regenerate.
>
> While developing, `dart run build_runner watch` re-generates on every
> save, so you do not have to run the command each time.

### What Drift generated

Open `expense_database.g.dart` and look for these names:

| Generated name | What it is |
| --- | --- |
| `$ExpensesTableTable` | The generated table description |
| `ExpenseRow` | One row as an immutable Dart object |
| `ExpensesTableCompanion` | Helper for inserts and updates |
| `expensesTable` | The accessor on the database (`select(expensesTable)`) |

---

## 8. Step 5 — Connect the screen

Open `lib/widgets/expenses.dart`. The big change: **no more `setState` and
no manual loading**. We listen to the stream instead.

### 5a. Let the widget accept a database (for tests)

```dart
class Expenses extends StatefulWidget {
  const Expenses({super.key, this.database});

  /// Optional database override. Tests pass an in-memory database here.
  final ExpenseDatabase? database;

  @override
  State<Expenses> createState() => _ExpensesState();
}
```

### 5b. Create the stream once

```dart
class _ExpensesState extends State<Expenses> {
  late final ExpenseDatabase _database;
  late final Stream<List<Expense>> _expensesStream;

  @override
  void initState() {
    super.initState();
    _database = widget.database ?? ExpenseDatabase();
    // Created once here: calling watchExpenses() inside build would start a
    // brand new query on every rebuild.
    _expensesStream = _database.watchExpenses();
  }
```

> **Important:** create the stream in `initState`, not in `build`. `build`
> runs many times, and each call would open a new query.

### 5c. Writing is now one line

```dart
Future<void> _addExpense(Expense expense) async {
  // No setState needed: the stream pushes the new list to the UI.
  await _database.insertExpense(expense);
}

Future<void> _removeExpense(Expense expense) async {
  await _database.deleteExpense(expense);
  if (!mounted) return;
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 3),
        content: Text('${expense.title} removed.'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => _database.insertExpense(expense),
        ),
      ),
    );
}
```

Notice the undo handler: it just re-inserts. No index bookkeeping, no
`setState`. The database changes, the stream fires, the list rebuilds.

### 5d. The list comes from a StreamBuilder

```dart
@override
Widget build(BuildContext context) {
  final width = MediaQuery.of(context).size.width;

  return StreamBuilder<List<Expense>>(
    stream: _expensesStream,
    builder: (context, snapshot) {
      final expenses = snapshot.data ?? const <Expense>[];

      Widget mainContent;
      if (snapshot.connectionState == ConnectionState.waiting) {
        mainContent = const Center(child: CircularProgressIndicator());
      } else if (expenses.isEmpty) {
        mainContent = Center(
          child: Text(
            'No expenses found. Start adding some!',
            style: Theme.of(context).textTheme.titleLarge,
          ),
        );
      } else {
        mainContent = ExpensesList(
          expenses: expenses,
          onRemoveExpense: _removeExpense,
        );
      }

      return Scaffold(
        appBar: AppBar(
          actions: [
            IconButton(
              onPressed: _openAddExpenseOverlay,
              icon: const Icon(Icons.add),
            ),
          ],
          title: const Text('MicroSkills Expense Tracker'),
        ),
        body: width < 600
            ? Column(children: [
                Chart(expenses: expenses),
                Expanded(child: mainContent),
              ])
            : Row(children: [
                Expanded(child: Chart(expenses: expenses)),
                Expanded(child: mainContent),
              ]),
      );
    },
  );
}
```

### The mental model

**sqflite:** change the database, then change the list, then call `setState`.

**Drift:** change the database. The stream tells the UI. The UI redraws.

One source of truth — the database.

---

## 9. Step 6 — Testing with Drift

Drift can run against an **in-memory** database. No plugin, no file, no
plugin setup — perfect for tests.

```dart
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:expense_tracker/data/expense_database.dart';
import 'package:expense_tracker/widgets/expenses.dart';

void main() {
  testWidgets('renders the expense tracker screen', (
    WidgetTester tester,
  ) async {
    final database = ExpenseDatabase(NativeDatabase.memory());

    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(home: Expenses(database: database)),
      );

      for (var attempt = 0; attempt < 100; attempt++) {
        await tester.pump();
        if (find.text('Flutter Course').evaluate().isNotEmpty) break;
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });

    expect(find.text('MicroSkills Expense Tracker'), findsOneWidget);
    expect(find.text('Flutter Course'), findsOneWidget);
    expect(find.text('Cinema'), findsOneWidget);

    await tester.runAsync(() => database.close());
  });
}
```

### Two gotchas worth knowing

**1. `NativeDatabase.memory()`** — an empty database that lives in RAM.
Every test starts clean, and it disappears when the test finishes.

**2. Close inside `runAsync`, not in `addTearDown`.** `database.close()`
waits for the active stream query to cancel. In the fake-async world of a
widget test that wait never finishes, and the test hangs forever. Closing
inside `tester.runAsync(() => database.close())` runs it in the real async
world and returns immediately.

---

## 10. Step 7 — Run it and verify on a device

```bash
flutter analyze
flutter test
flutter run
```

Then check the real file on the phone:

```bash
adb shell run-as tz.ac.microskills.expense_tracker ls -l app_flutter
```

```
-rw------- 1 u0_a224 u0_a224 12288 expenses.sqlite
```

Look inside it:

```bash
adb exec-out run-as tz.ac.microskills.expense_tracker \
    cat app_flutter/expenses.sqlite > /tmp/expenses.sqlite

sqlite3 /tmp/expenses.sqlite ".schema"
sqlite3 /tmp/expenses.sqlite "select title, amount, category from expenses_table;"
```

The schema Drift created:

```sql
CREATE TABLE "expenses_table" (
  "id" TEXT NOT NULL,
  "title" TEXT NOT NULL,
  "amount" REAL NOT NULL,
  "date" INTEGER NOT NULL,
  "category" TEXT NOT NULL,
  PRIMARY KEY ("id")
);
```

And the rows:

```
+------------------+--------+----------+
| title            | amount | category |
+------------------+--------+----------+
| Flutter Course   |  19.99 | work     |
| Cinema           |  15.00 | leisure  |
+------------------+--------+----------+
```

### Two differences from sqflite

| | sqflite | Drift |
| --- | --- | --- |
| File name | `databases/expenses.db` | `app_flutter/expenses.sqlite` |
| Table name | `expenses` | `expenses_table` |
| Date column | TEXT (`2026-12-18T...`) | INTEGER (Unix seconds) |

> **A new library means a new file.** Drift uses a different folder and
> file name, so any expenses saved by the sqflite version do not appear.
> In a real app you would write a one-time migration that reads the old
> file and inserts the rows into the new one.

---

## 11. Troubleshooting

| Symptom | Cause | Fix |
| --- | --- | --- |
| `Undefined name 'ExpensesCompanion'` | Table class was renamed | Use `ExpensesTableCompanion` |
| `Undefined getter 'expenses'` | Table class is `ExpensesTable` | Use the accessor `expensesTable` |
| `ambiguous_import` for `Expenses` | Table class named `Expenses` clashes with the widget | Rename the table class |
| "The getter isn't defined" after editing the table | Code generator was not re-run | `dart run build_runner build` |
| Test hangs forever | `database.close()` called in `addTearDown` | Close inside `tester.runAsync` |
| Data does not persist | Opened `NativeDatabase.memory()` | The app must use `driftDatabase(...)` |
| Duplicates on Undo | Insert without replace mode | Use `InsertMode.insertOrReplace` |
| Table always empty | `onCreate` not called | The database file already existed; uninstall the app |
| `type 'int' is not a subtype of 'String'` | A converter returned the wrong type | Check `textEnum<...>()` matches the enum |

---

## 12. Drift vs sqflite — side by side

| | sqflite | Drift |
| --- | --- | --- |
| SQL | You write it as strings | Generated from your classes |
| Mapping | You write `toMap` / `fromMap` | Generated (`ExpenseRow`) |
| Column typos | Found at runtime | Found at compile time |
| Watching changes | Not built in | `watch()` returns a `Stream` |
| Code generation | None | Yes — `build_runner` |
| Migrations | `onUpgrade` with raw SQL | `MigrationStrategy` helpers |
| Size of setup | Smaller | Larger (extra packages + generated file) |

**Rough rule of thumb:** sqflite is simple and transparent; Drift is more
machinery but pays you back in safety and the stream queries.

---

## 13. Glossary

| Term | Meaning |
| --- | --- |
| **ORM** | Object–Relational Mapper — translates Dart objects to rows |
| **Code generation** | A tool writes code for you into a `.g.dart` file |
| **Generated file** | A file with `.g.dart` in the name. Never edit it |
| **Companion** | A helper object used for inserts and updates (`Value(...)`) |
| **Stream query** | A query that re-runs and re-emits when the data changes |
| **Migration** | Changing the table shape without losing data |
| **`schemaVersion`** | A number you raise when the shape changes |
| **`NativeDatabase.memory()`** | An in-memory database for tests |
| **`INSERT OR REPLACE`** | Insert; if the id exists, replace the row |

---

## 14. Exercises for students

1. **Newest first.** Change `watchExpenses()` so the newest expense comes
   first. (Hint: `select(expensesTable)..orderBy([(r) => OrderingTerm.desc(r.date)])`.)
2. **Search.** Add a method that watches only expenses whose title contains
   some text.
3. **Add a column.** Add a `note` column to `ExpensesTable`. What happens to
   the phone that already has the database? Explain what `schemaVersion = 2`
   and `onUpgrade` would do.
4. **Custom table name.** Rename the table from `expenses_table` to
   `expenses`. (Hint: `@override String get tableName => 'expenses';`.)
5. **Why not `setState`?** In your own words: what is the difference between
   "change the list then rebuild" and "change the database, let the stream
   rebuild"?

---

## 15. Where to go next

- **Migrations:** `MigrationStrategy.onUpgrade` and `schemaVersion` — how a
  real app changes its schema without losing user data.
- **Type converters:** store your own classes (for example a `Money` type)
  in a column with `TypeConverter`.
- **Aggregate queries:** `select(...)..addColumns([...])` for totals and
  counts — the chart screen could read its totals from SQL.
- **drift_dev tooling:** `dart run drift_dev schema steps` and
  `schema dump` to write and test migrations.

Same single file on the phone, same promise — and now the compiler checks
your queries for you.

---

*End of tutorial.*
