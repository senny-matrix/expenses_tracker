import 'package:expense_tracker/data/expense_database.dart';
import 'package:expense_tracker/widgets/chart/chart.dart';
import 'package:expense_tracker/widgets/expenses_list/expenses_list.dart';
import 'package:expense_tracker/models/expense.dart';
import 'package:expense_tracker/widgets/new_expense.dart';
import 'package:flutter/material.dart';

class Expenses extends StatefulWidget {
  const Expenses({super.key, this.database});

  /// Optional database override. Tests pass an in-memory database here.
  final ExpenseDatabase? database;

  @override
  State<Expenses> createState() => _ExpensesState();
}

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

  void _openAddExpenseOverlay() {
    showModalBottomSheet(
      useSafeArea: true,
      isScrollControlled: true,
      context: context,
      builder: (ctx) => NewExpense(onAddExpense: _addExpense),
    );
  }

  Future<void> _addExpense(Expense expense) async {
    // No setState needed: the stream pushes the new list to the UI.
    await _database.insertExpense(expense);
  }

  Future<void> _removeExpense(Expense expense) async {
    await _database.deleteExpense(expense);
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 3),
        content: Text('${expense.title} removed.'),
        action: SnackBarAction(
          label: 'Undo',
          // Re-inserting with the same id puts the row back.
          onPressed: () => _database.insertExpense(expense),
        ),
      ),
    );
  }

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
              ? Column(
                  children: [
                    Chart(expenses: expenses),
                    Expanded(child: mainContent),
                  ],
                )
              : Row(
                  children: [
                    Expanded(child: Chart(expenses: expenses)),
                    Expanded(child: mainContent),
                  ],
                ),
        );
      },
    );
  }
}
