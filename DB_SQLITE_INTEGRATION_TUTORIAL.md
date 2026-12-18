# Saving Data on the Phone with SQLite

**A step-by-step tutorial for the Expense Tracker Flutter app**

---

## 1. What you will build

Right now the Expense Tracker has a problem: every time you close the app,
all your expenses disappear. They were only kept in memory (a Dart `List`)
while the app was running.

By the end of this tutorial, you will have:

- A real **database** that lives inside the phone
- Expenses that **survive** closing the app, restarting the phone, and
  losing the network connection
- No cloud, no account, no internet permission needed

You will do this in **eight small steps**. Take your time — each step
explains *why*, not just *what*.

---

## 2. Before you start

You should already have:

- The Expense Tracker project, building and running on a device or emulator
- Flutter installed and working (`flutter --version` should work)
- About 30 minutes

You will work on a branch, so your existing code is safe:

```bash
git checkout -b 38-persistence
```

If that branch already exists, just switch to it:

```bash
git checkout 38-persistence
```

> **Checkpoint:** run `flutter run` once now. You should see the two
> demo expenses ("Flutter Course" and "Cinema"). They will vanish when you
> close the app — that is the problem we are about to fix.

---

## 3. The big idea: what is a database?

### A story

Imagine you are keeping track of expenses on a **whiteboard**. You write
everything down. It works great — until someone erases the board (or the
phone restarts). The whiteboard is our Dart `List`: it only lives in memory.

A **database** is a **notebook**: it is written down somewhere that
outlasts the session.

### Why SQLite?

SQLite is a database that is **built into Android** (and iOS, and macOS).
It stores everything in **one small file** on the phone. It is:

| Property | Why that matters |
| --- | --- |
| Local | No internet needed, works on a plane |
| Fast | Built for millions of rows |
| Private | The file sits in the app's private folder |
| Battle-tested | Most phones in the world use it every day |

### How a database is shaped

Think of a **spreadsheet**:

- A **table** is one spreadsheet (we will have one, called `expenses`)
- A **row** is one line in the spreadsheet (one expense)
- A **column** is one piece of information (title, amount, date, category)

```
expenses
+----+----------------+--------+---------------+----------+
| id | title          | amount | date          | category |
+----+----------------+--------+---------------+----------+
| a1 | Flutter Course |  19.99 | 2026-12-18... | work     |
| b2 | Cinema         |  15.00 | 2026-12-18... | leisure  |
+----+----------------+--------+---------------+----------+
```

That is the whole idea. Now let's build it.

---

## 4. Step 1 — Add the packages

Flutter itself does not ship a database plugin; we add one.

```bash
flutter pub add sqflite path
flutter pub add --dev sqflite_common_ffi
```

What each one does:

| Package | What it is for |
| --- | --- |
| `sqflite` | The bridge between Dart and the phone's SQLite engine |
| `path` | Builds the file path correctly (`expenses.db`) |
| `sqflite_common_ffi` *(testing only)* | Lets your **computer** run SQLite during tests, because the phone plugin does not exist there |

`pubspec.yaml` will now contain:

```yaml
dependencies:
  sqflite: ^2.4.7
  path: ^1.9.1

dev_dependencies:
  sqflite_common_ffi: ^2.3.6
```

> **Why `--dev` for the third one?** It is only used while testing. Mobile
> apps never ship it to users.

---

## 5. Step 2 — Teach `Expense` how to save itself

Our `Expense` model is a Dart object. SQLite only understands simple values
like text and numbers. So we need two translator functions:

- `toMap()` — Dart object → database row
- `fromMap()` — database row → Dart object

Open `lib/models/expense.dart` and update the `Expense` class:

```dart
class Expense {
  Expense({
    required this.title,
    required this.amount,
    required this.date,
    required this.category,
    String? id,        // <-- NEW: optional id
  }) : id = id ?? uuid.v4();

  /// Rebuilds an expense from a database row.
  factory Expense.fromMap(Map<String, Object?> map) {
    return Expense(
      id: map['id'] as String,
      title: map['title'] as String,
      amount: (map['amount'] as num).toDouble(),
      date: DateTime.parse(map['date'] as String),
      category: Category.values.byName(map['category'] as String),
    );
  }

  final String id;
  final String title;
  final double amount;
  final DateTime date;
  final Category category;

  /// The row to write to SQLite.
  Map<String, Object?> toMap() {
    return {
      'id': id,
      'title': title,
      'amount': amount,
      'date': date.toIso8601String(),
      'category': category.name,
    };
  }
}
```

### Four small decisions worth understanding

**1. Why is `id` now optional?**

Before, the constructor always made a brand-new id:
`id = uuid.v4()`. That is perfect when the user creates an expense. But
when we **read** an expense back from the database, it already *has* an
id — and we must keep it, otherwise deleting would target the wrong row.

**2. Why `(map['amount'] as num).toDouble()`?**

SQLite may hand back a whole number like `15` as an `int` instead of a
`double`. Casting straight to `double` would crash. Casting through `num`
first (which covers both) is the safe way.

**3. Why store the date as text?**

SQLite has no date type. Turning the date into an ISO string
(`2026-12-18T08:49:09.012294`) and parsing it back is lossless.

**4. Why store the category as a name?**

Enums cannot be stored directly. We save `category.name` (for example
`"leisure"`) and read it back with `Category.values.byName(...)`.

---

## 6. Step 3 — Create the database class

Create a new file:

```
lib/data/expense_database.dart
```

```dart
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'package:expense_tracker/models/expense.dart';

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
  }
}
```

### What is happening here?

| Piece | Meaning |
| --- | --- |
| `getDatabasesPath()` | A folder that only your app can read — the phone's private area |
| `_fileName` | The single file that holds everything |
| `_version` | A number you raise later if you change the table shape |
| `onCreate` | Runs **once**, the first time the app runs on a device |

### Reading the SQL

```sql
CREATE TABLE expenses (
  id       TEXT PRIMARY KEY,
  title    TEXT NOT NULL,
  amount   REAL NOT NULL,
  date     TEXT NOT NULL,
  category TEXT NOT NULL
);
```

- `TEXT`, `REAL` — column types (text and decimal number)
- `PRIMARY KEY` — every row must have a unique `id`; no duplicates
- `NOT NULL` — the column must always have a value

### Seeding demo data (optional)

To keep the demo expenses, seed them inside `_onCreate`:

```dart
final now = DateTime.now();
for (final expense in [
  Expense(title: 'Flutter Course', amount: 19.99, date: now, category: Category.work),
  Expense(title: 'Cinema', amount: 15.00, date: now, category: Category.leisure),
]) {
  await db.insert(_table, expense.toMap());
}
```

> **Important:** `_onCreate` runs **only once**, on the very first launch.
> If a student deletes the seeded expenses, they stay deleted. That is
> exactly what we want.

---

## 7. Step 4 — Reading and writing (CRUD)

*CRUD* means **C**reate, **R**ead, **U**pdate, **D**elete. Add these three
methods inside `ExpenseDatabase`:

```dart
/// READ — all stored expenses.
Future<List<Expense>> loadExpenses() async {
  final db = await _database;
  final rows = await db.query(_table);
  return rows.map(Expense.fromMap).toList();
}

/// CREATE (or replace) — save one expense.
Future<void> insertExpense(Expense expense) async {
  final db = await _database;
  await db.insert(
    _table,
    expense.toMap(),
    conflictAlgorithm: ConflictAlgorithm.replace,
  );
}

/// DELETE — remove one expense by its id.
Future<void> deleteExpense(Expense expense) async {
  final db = await _database;
  await db.delete(_table, where: 'id = ?', whereArgs: [expense.id]);
}
```

### Why `ConflictAlgorithm.replace`?

This one line is what makes **Undo** work. When we restore a deleted
expense, it still has its old `id`. Without `replace`, SQLite would refuse
because a row with that id already exists. With it, the row is written
back exactly as it was.

### Why `where: 'id = ?'`?

The `?` is a **parameter placeholder**. The value (`expense.id`) goes in
`whereArgs`. This is the safe way to build a query — it prevents a
security problem called *SQL injection*.

---

## 8. Step 5 — Connect the screen to the database

Open `lib/widgets/expenses.dart`. Three changes are needed.

### 5a. Replace the hard-coded list

Before:

```dart
final List<Expense> _registeredExpenses = [
  Expense(title: 'Flutter Course', ...),
  Expense(title: 'Cinema', ...),
];
```

After:

```dart
final _database = ExpenseDatabase();
List<Expense> _registeredExpenses = [];
bool _isLoading = true;
```

### 5b. Load once when the screen appears

```dart
@override
void initState() {
  super.initState();
  _loadExpenses();
}

Future<void> _loadExpenses() async {
  final expenses = await _database.loadExpenses();
  // The widget may have been disposed while the query was running.
  if (!mounted) {
    return;
  }
  setState(() {
    _registeredExpenses = expenses;
    _isLoading = false;
  });
}
```

> **Why `if (!mounted) return;`?**
> Reading from the database takes a moment. The user might close the screen
> while we wait. `mounted` asks: *"does this widget still exist?"* Calling
> `setState` after it is gone would crash the app.

In `build`, show a spinner while loading:

```dart
if (_isLoading) {
  mainContent = const Center(child: CircularProgressIndicator());
} else if (_registeredExpenses.isNotEmpty) {
  mainContent = ExpensesList(
    expenses: _registeredExpenses,
    onRemoveExpense: _removeExpense,
  );
}
```

### 5c. Write to the database on every change

```dart
Future<void> _addExpense(Expense expense) async {
  await _database.insertExpense(expense);
  if (!mounted) return;
  setState(() {
    _registeredExpenses.add(expense);
  });
}
```

And for deleting — notice the **Undo** now re-inserts the row too:

```dart
Future<void> _removeExpense(Expense expense) async {
  final expenseIndex = _registeredExpenses.indexOf(expense);
  await _database.deleteExpense(expense);
  if (!mounted) return;
  setState(() {
    _registeredExpenses.remove(expense);
  });

  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 3),
        content: Text('${expense.title} removed.'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () async {
            await _database.insertExpense(expense);   // put the row back
            if (!mounted) return;
            setState(() {
              _registeredExpenses.insert(
                expenseIndex.clamp(0, _registeredExpenses.length),
                expense,
              );
            });
          },
        ),
      ),
    );
}
```

> **Why `clamp`?** The list may have grown or shrunk since we saved the
> index. `clamp` keeps the position inside the valid range.

### The pattern to remember

**Every change goes to the database first, then to the screen.** The
database is the source of truth. The `List` is just a copy the UI draws.

---

## 9. Step 6 — Testing (and why tests need a helper)

Widget tests run on your **computer**, not on a phone. Your computer does
not have the `sqflite` plugin, so tests need a stand-in that runs a real
SQLite engine. That is what `sqflite_common_ffi` is for.

In `test/widget_test.dart`:

```dart
setUpAll(() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
});

setUp(() async {
  final dir = await databaseFactory.getDatabasesPath();
  await databaseFactory.deleteDatabase(p.join(dir, 'expenses.db'));
});
```

Then the test itself must **wait for the data** rather than guess a delay:

```dart
await tester.runAsync(() async {
  await tester.pumpWidget(const MaterialApp(home: Expenses()));

  for (var attempt = 0; attempt < 100; attempt++) {
    await tester.pump();
    if (find.text('Flutter Course').evaluate().isNotEmpty) break;
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
});

expect(find.text('Flutter Course'), findsOneWidget);
```

> **Why not `await Future.delayed(Duration(milliseconds: 200))`?**
> That is a *guess*. On a slow machine 200 ms is too short, and the test
> fails for no reason. Waiting until the text appears is **reliable**.

---

## 10. Step 7 — Run it and check

```bash
flutter analyze
flutter test
flutter run
```

Now prove it actually persists. With the app running on a device:

```bash
# stop the app completely
adb shell am force-stop tz.ac.microskills.expense_tracker

# start it again
adb shell am start -n tz.ac.microskills.expense_tracker/.MainActivity
```

Your expenses should still be there.

To look inside the database file itself:

```bash
adb exec-out run-as tz.ac.microskills.expense_tracker \
    cat databases/expenses.db > /tmp/expenses.db

sqlite3 /tmp/expenses.db "select title, amount, category from expenses;"
```

You should see:

```
+----------------+--------+----------+
| title          | amount | category |
+----------------+--------+----------+
| Flutter Course |  19.99 | work     |
| Cinema         |   15.0 | leisure  |
+----------------+--------+----------+
```

You can even see the file on the device:

```bash
adb shell run-as tz.ac.microskills.expense_tracker ls -l databases
```

```
-rw------- 1 u0_a224 u0_a224 20480 expenses.db
```

That single file **is** your database.

---

## 11. Troubleshooting

| Symptom | Cause | Fix |
| --- | --- | --- |
| `MissingPluginException` in tests | ffi not initialised | Add the `setUpAll` block from Step 6 |
| Test fails sometimes | Fixed delay too short | Pump until the text appears |
| `type 'int' is not a subtype of type 'double'` | Casting straight to `double` | Use `(value as num).toDouble()` |
| Expenses reappear after deleting | Seeding runs again? | It should not — check seeding is only inside `_onCreate` |
| Duplicate rows on Undo | Insert hit the primary key | Use `ConflictAlgorithm.replace` |
| `Bad state: no element` on Undo | Saved index out of range | `expenseIndex.clamp(0, list.length)` |
| Crash after a slow query | `setState` after dispose | Add `if (!mounted) return;` |
| Old data still there after a schema change | Database file is cached | Uninstall the app, or raise `_version` and write `onUpgrade` |

---

## 12. Glossary

| Term | Meaning |
| --- | --- |
| **SQLite** | A small database engine built into Android and iOS |
| **Table** | A grid of data (like a spreadsheet) |
| **Row** | One record (one expense) |
| **Column** | One field (amount, title, ...) |
| **Schema** | The description of a table's shape (its columns) |
| **Primary key** | A column that uniquely identifies each row |
| **CRUD** | Create, Read, Update, Delete |
| **Migration** | Changing a table shape without losing data (via `onUpgrade`) |
| **Seed** | Putting starter data in a brand-new database |
| **`mounted`** | Whether a widget still exists in the tree |
| **ffi** | Foreign Function Interface — lets Dart call native SQLite on the computer |

---

## 13. Exercises for students

1. **Newest first.** Change `loadExpenses()` to show the newest expense at
   the top. (Hint: `orderBy: 'date DESC'`.)
2. **Edit an expense.** Add a method to update a title. Since `insert`
   already replaces, what do you need for an update?
3. **Search.** Add a method that returns only expenses whose title contains
   some text. (Hint: `where: 'title LIKE ?'`, `whereArgs: ['%text%']`.)
4. **What breaks?** Add a new column to the table. What happens to phones
   that already have the old database? Explain in your own words how
   `_version` and `onUpgrade` would fix it.
5. **Think about privacy.** Where is the file stored, and who can read it?
   Why does that answer the question "do I need a cloud service?"?

---

## 14. Where to go next

The three methods above are the "plain SQL" way to do persistence — you can
see exactly what is happening, which is why it is the best place to start.

Once this feels comfortable, the next step is **drift**, a tool that
generates the SQL for you and checks your queries at compile time so that
typos become errors instead of runtime surprises. It also offers
`Stream` queries, which automatically update the screen whenever the
database changes.

Same idea, same single file on the phone — just a friendlier layer on top.

---

*End of tutorial.*
