import 'package:csv/csv.dart';

import 'package:expense_tracker/models/expense.dart';

/// The columns written to a backup file, in order.
const expenseCsvColumns = [
  'id',
  'title',
  'amount',
  'date',
  'category',
  'description',
];

/// Thrown when a CSV file cannot be read as an expense backup.
class ExpenseCsvFormatException implements Exception {
  ExpenseCsvFormatException(this.message);

  /// A message that can be shown to the user as-is.
  final String message;

  @override
  String toString() => message;
}

/// Writes [expenses] as CSV.
///
/// A UTF-8 BOM is included so that spreadsheet apps (Excel in particular)
/// read the file with the right encoding, emoji titles included.
String encodeExpensesCsv(List<Expense> expenses) {
  final rows = <List<dynamic>>[
    expenseCsvColumns,
    for (final expense in expenses)
      [
        expense.id,
        expense.title,
        expense.amount,
        expense.date.toIso8601String(),
        expense.category.name,
        expense.description ?? '',
      ],
  ];
  return Csv(addBom: true).encode(rows);
}

/// Reads expenses from a CSV written by [encodeExpensesCsv].
///
/// The first row must be a header. Columns are matched by name, so their
/// order does not matter and extra columns are ignored. A missing `id`
/// column is allowed: new ids are generated.
///
/// Throws [ExpenseCsvFormatException] with a line number when a row cannot
/// be understood.
List<Expense> decodeExpensesCsv(String input) {
  // The decoder detects the delimiter and strips a UTF-8 BOM itself.
  final rows = Csv().decode(input);
  if (rows.isEmpty) {
    throw ExpenseCsvFormatException('The file is empty.');
  }

  final header = rows.first
      .map((cell) => cell.toString().trim().toLowerCase())
      .toList();

  int? column(String name) {
    final index = header.indexOf(name);
    return index == -1 ? null : index;
  }

  final idColumn = column('id');
  final titleColumn = column('title');
  final amountColumn = column('amount');
  final dateColumn = column('date');
  final categoryColumn = column('category');
  // Optional: backup files written before descriptions existed do not
  // have this column, and older files must still import.
  final descriptionColumn = column('description');

  final missing = [
    if (titleColumn == null) 'title',
    if (amountColumn == null) 'amount',
    if (dateColumn == null) 'date',
    if (categoryColumn == null) 'category',
  ];
  if (missing.isNotEmpty) {
    throw ExpenseCsvFormatException(
      'The file is missing the column(s): ${missing.join(', ')}.',
    );
  }

  final expenses = <Expense>[];

  for (var r = 1; r < rows.length; r++) {
    final row = rows[r];
    final line = r + 1; // header is line 1

    String cell(int? index) {
      if (index == null || index >= row.length) {
        return '';
      }
      return row[index].toString().trim();
    }

    final title = cell(titleColumn);
    final amountText = cell(amountColumn);
    final dateText = cell(dateColumn);
    final categoryText = cell(categoryColumn);
    final id = cell(idColumn);

    // Skip completely blank lines.
    if (title.isEmpty &&
        amountText.isEmpty &&
        dateText.isEmpty &&
        categoryText.isEmpty) {
      continue;
    }

    if (title.isEmpty) {
      throw ExpenseCsvFormatException('Line $line: "title" is empty.');
    }
    if (title.length > 50) {
      throw ExpenseCsvFormatException(
        'Line $line: the title is longer than 50 characters.',
      );
    }

    final amount = double.tryParse(amountText);
    if (amount == null) {
      throw ExpenseCsvFormatException(
        'Line $line: "$amountText" is not a number. '
        'Use a dot for decimals, e.g. 19.99.',
      );
    }
    if (amount <= 0) {
      throw ExpenseCsvFormatException(
        'Line $line: the amount must be greater than zero.',
      );
    }

    final date = DateTime.tryParse(dateText);
    if (date == null) {
      throw ExpenseCsvFormatException(
        'Line $line: "$dateText" is not a date. Use e.g. 2026-12-18.',
      );
    }

    final category = _categoryByName(categoryText);
    if (category == null) {
      throw ExpenseCsvFormatException(
        'Line $line: "$categoryText" is not a category. '
        'Use one of: ${Category.values.map((c) => c.name).join(', ')}.',
      );
    }

    final description = cell(descriptionColumn);
    if (description.length > maxDescriptionLength) {
      throw ExpenseCsvFormatException(
        'Line $line: the description is longer than '
        '$maxDescriptionLength characters.',
      );
    }

    expenses.add(
      Expense(
        // A missing id is fine: Expense generates a fresh one.
        id: id.isEmpty ? null : id,
        title: title,
        amount: amount,
        date: date,
        category: category,
        // A blank cell means "no description", not an empty string.
        description: description.isEmpty ? null : description,
      ),
    );
  }

  return expenses;
}

Category? _categoryByName(String raw) {
  final name = raw.trim().toLowerCase();
  for (final category in Category.values) {
    if (category.name == name) {
      return category;
    }
  }
  return null;
}
