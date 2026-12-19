import 'dart:convert';
import 'dart:typed_data';

import 'package:expense_tracker/data/expense_csv.dart';
import 'package:expense_tracker/data/expense_database.dart';
import 'package:expense_tracker/widgets/chart/chart.dart';
import 'package:expense_tracker/widgets/date_filter_bar.dart';
import 'package:expense_tracker/widgets/expenses_list/expenses_list.dart';
import 'package:expense_tracker/models/date_filter.dart';
import 'package:expense_tracker/models/expense.dart';
import 'package:expense_tracker/widgets/new_expense.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class Expenses extends StatefulWidget {
  const Expenses({super.key, this.database, this.now});

  /// Optional database override. Tests pass an in-memory database here.
  final ExpenseDatabase? database;

  /// Clock override for the date filters. Tests pin "today" here; the app
  /// leaves it null and uses [DateTime.now].
  final DateTime? now;

  @override
  State<Expenses> createState() => _ExpensesState();
}

class _ExpensesState extends State<Expenses> {
  late final ExpenseDatabase _database;
  late final Stream<List<Expense>> _expensesStream;

  /// Which dates the list is narrowed down to. "All" is the default so the
  /// screen looks and behaves as before until a filter is chosen.
  DateFilter _dateFilter = const DateFilter.all();

  DateTime get _now => widget.now ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _database = widget.database ?? ExpenseDatabase();
    // Created once here: calling watchExpenses() inside build would start a
    // brand new query on every rebuild.
    _expensesStream = _database.watchExpenses();
  }

  void _openExpenseOverlay({Expense? expense}) {
    showModalBottomSheet(
      useSafeArea: true,
      isScrollControlled: true,
      context: context,
      // Passing an expense puts the form in edit mode: it opens prefilled
      // and saves with the same id.
      builder: (ctx) => NewExpense(
        expense: expense,
        onSubmit: expense == null ? _addExpense : _updateExpense,
      ),
    );
  }

  Future<void> _addExpense(Expense expense) async {
    // No setState needed: the stream pushes the new list to the UI.
    await _database.insertExpense(expense);
  }

  Future<void> _updateExpense(Expense expense) async {
    await _database.updateExpense(expense);
    if (!mounted) {
      return;
    }
    _showMessage('${expense.title} updated.');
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

  /// Writes every expense to a CSV file chosen by the user.
  Future<void> _exportExpenses() async {
    final expenses = await _database.loadExpenses();
    if (!mounted) {
      return;
    }
    if (expenses.isEmpty) {
      _showMessage('There are no expenses to export.');
      return;
    }

    final csvText = encodeExpensesCsv(expenses);
    final fileName =
        'expenses-${DateFormat('yyyyMMdd-HHmm').format(DateTime.now())}.csv';

    // The system save dialog (Storage Access Framework on Android) lets the
    // user pick where to put the file - Downloads, Drive, a USB stick -
    // without the app needing any storage permission.
    final uri = await FilePicker.saveFile(
      dialogTitle: 'Save expenses backup',
      fileName: fileName,
      mimeType: 'text/csv',
      bytes: Uint8List.fromList(utf8.encode(csvText)),
    );
    if (uri == null || !mounted) {
      return; // The user cancelled the dialog.
    }
    _showMessage('Exported ${expenses.length} expenses to $fileName.');
  }

  /// Reads a CSV file chosen by the user and merges it into the database.
  Future<void> _importExpenses() async {
    final file = await FilePicker.pickFile(
      dialogTitle: 'Choose an expenses backup (CSV)',
      // FileType.any on purpose: some file managers report CSV files as
      // text/plain or application/octet-stream, and a filter would hide them.
      type: FileType.any,
    );
    if (file == null || !mounted) {
      return; // The user cancelled the dialog.
    }

    final List<Expense> expenses;
    try {
      final bytes = await file.readAsBytes();
      // allowMalformed keeps a broken character from aborting the import.
      final text = utf8.decode(bytes, allowMalformed: true);
      expenses = decodeExpensesCsv(text);
    } on ExpenseCsvFormatException catch (error) {
      await _showImportError(error.message);
      return;
    } catch (error) {
      await _showImportError('The file could not be read: $error');
      return;
    }

    if (expenses.isEmpty) {
      await _showImportError('The file does not contain any expenses.');
      return;
    }

    await _database.importExpenses(expenses);
    if (!mounted) {
      return;
    }
    _showMessage('Imported ${expenses.length} expenses from ${file.name}.');
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _showImportError(String message) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Import failed'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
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

        // The filter only affects what is shown: the chart and the database
        // still see every expense.
        final visibleExpenses = expenses
            .where((expense) => _dateFilter.contains(expense.date, now: _now))
            .toList();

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
        } else if (visibleExpenses.isEmpty) {
          mainContent = Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'No expenses found for ${_dateFilter.describe()}.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
          );
        } else {
          mainContent = ExpensesList(
            expenses: visibleExpenses,
            onRemoveExpense: _removeExpense,
            onEditExpense: (expense) => _openExpenseOverlay(expense: expense),
          );
        }

        return Scaffold(
          appBar: AppBar(
            actions: [
              IconButton(
                onPressed: _openExpenseOverlay,
                icon: const Icon(Icons.add),
              ),
              PopupMenuButton<String>(
                tooltip: 'Backup',
                onSelected: (value) {
                  switch (value) {
                    case 'export':
                      _exportExpenses();
                    case 'import':
                      _importExpenses();
                  }
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(
                    value: 'export',
                    child: Row(
                      children: [
                        Icon(Icons.upload_file),
                        SizedBox(width: 12),
                        Text('Export to CSV'),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'import',
                    child: Row(
                      children: [
                        Icon(Icons.file_download_outlined),
                        SizedBox(width: 12),
                        Text('Import from CSV'),
                      ],
                    ),
                  ),
                ],
              ),
            ],
            title: const Text('MicroSkills Expense Tracker'),
          ),
          body: Column(
            children: [
              DateFilterBar(
                selected: _dateFilter,
                now: widget.now,
                onChanged: (filter) => setState(() => _dateFilter = filter),
              ),
              Expanded(
                child: width < 600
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
              ),
            ],
          ),
        );
      },
    );
  }
}
