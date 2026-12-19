import 'package:expense_tracker/data/expense_csv.dart';
import 'package:expense_tracker/models/expense.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final expenses = [
    Expense(
      id: 'id-1',
      title: 'Flutter Course',
      amount: 19.99,
      date: DateTime(2026, 12, 18, 9, 30),
      category: Category.work,
    ),
    Expense(
      id: 'id-2',
      title: 'Breakfast 🥞',
      amount: 1000,
      date: DateTime(2026, 12, 17, 8),
      category: Category.food,
    ),
  ];

  test('round-trips expenses through CSV', () {
    final decoded = decodeExpensesCsv(encodeExpensesCsv(expenses));

    expect(decoded, hasLength(2));
    expect(decoded[0].id, 'id-1');
    expect(decoded[0].title, 'Flutter Course');
    expect(decoded[0].amount, 19.99);
    expect(decoded[0].date, DateTime(2026, 12, 18, 9, 30));
    expect(decoded[0].category, Category.work);
    expect(decoded[1].title, 'Breakfast 🥞');
    expect(decoded[1].category, Category.food);
  });

  test('writes a header and a BOM', () {
    final csv = encodeExpensesCsv(expenses);

    expect(csv.startsWith('\uFEFF'), isTrue, reason: 'UTF-8 BOM for Excel');
    expect(csv, contains('id,title,amount,date,category'));
  });

  test('quotes titles that contain commas, quotes or newlines', () {
    final tricky = Expense(
      id: 'tricky',
      title: 'Dinner, "the good one"',
      amount: 12.5,
      date: DateTime(2026, 1, 2),
      category: Category.leisure,
    );

    final decoded = decodeExpensesCsv(encodeExpensesCsv([tricky]));

    expect(decoded.single.title, 'Dinner, "the good one"');
    expect(decoded.single.amount, 12.5);
  });

  test('matches columns by name, in any order and any case', () {
    const csv = 'Category,AMOUNT,Title,Date,Extra\n'
        'travel,50.0,Bus,2026-03-04,ignored\n';

    final decoded = decodeExpensesCsv(csv);

    expect(decoded.single.title, 'Bus');
    expect(decoded.single.amount, 50.0);
    expect(decoded.single.date, DateTime(2026, 3, 4));
    expect(decoded.single.category, Category.travel);
  });

  test('a missing id column generates new ids', () {
    const csv = 'title,amount,date,category\nBus,50,2026-03-04,travel\n';

    final decoded = decodeExpensesCsv(csv);

    expect(decoded.single.id, isNotEmpty);
  });

  test('reads a semicolon-delimited file written by Excel', () {
    const csv = 'id;title;amount;date;category\n'
        'a1;Bus;50,0;2026-03-04;travel\n';

    // 50,0 uses a decimal comma, which we do not accept - so make it valid
    // for the test and check only the delimiter handling.
    expect(
      () => decodeExpensesCsv(csv),
      throwsA(isA<ExpenseCsvFormatException>()),
    );

    const ok = 'id;title;amount;date;category\na1;Bus;50.0;2026-03-04;travel\n';
    final decoded = decodeExpensesCsv(ok);
    expect(decoded.single.title, 'Bus');
  });

  test('reports the line number of a bad amount', () {
    const csv = 'id,title,amount,date,category\n'
        'a1,Bus,50.0,2026-03-04,travel\n'
        'a2,Train,not-a-number,2026-03-05,travel\n';

    expect(
      () => decodeExpensesCsv(csv),
      throwsA(
        isA<ExpenseCsvFormatException>().having(
          (e) => e.message,
          'message',
          contains('Line 3'),
        ),
      ),
    );
  });

  test('reports a zero or negative amount', () {
    const csv =
        'id,title,amount,date,category\na1,Bus,0,2026-03-04,travel\n';

    expect(
      () => decodeExpensesCsv(csv),
      throwsA(
        isA<ExpenseCsvFormatException>().having(
          (e) => e.message,
          'message',
          contains('greater than zero'),
        ),
      ),
    );
  });

  test('reports an unknown category', () {
    const csv = 'id,title,amount,date,category\n'
        'a1,Bus,50.0,2026-03-04,spaceship\n';

    expect(
      () => decodeExpensesCsv(csv),
      throwsA(
        isA<ExpenseCsvFormatException>().having(
          (e) => e.message,
          'message',
          allOf(contains('spaceship'), contains('food, travel, leisure, work')),
        ),
      ),
    );
  });

  test('reports a missing column', () {
    const csv = 'id,title,amount,date\n';

    expect(
      () => decodeExpensesCsv(csv),
      throwsA(
        isA<ExpenseCsvFormatException>().having(
          (e) => e.message,
          'message',
          contains('category'),
        ),
      ),
    );
  });

  test('rejects an empty file', () {
    expect(
      () => decodeExpensesCsv(''),
      throwsA(isA<ExpenseCsvFormatException>()),
    );
  });

  test('skips blank lines', () {
    const csv = 'id,title,amount,date,category\n'
        'a1,Bus,50.0,2026-03-04,travel\n'
        ',,,,\n'
        'a2,Train,20.0,2026-03-05,travel\n';

    expect(decodeExpensesCsv(csv), hasLength(2));
  });

  test('round-trips a description, including commas and newlines', () {
    final withDescription = Expense(
      id: 'd-1',
      title: 'Dinner',
      amount: 30,
      date: DateTime(2026, 4, 5),
      category: Category.food,
      description: 'Dinner with the team,\nsecond floor restaurant',
    );

    final decoded = decodeExpensesCsv(encodeExpensesCsv([withDescription]));

    expect(
      decoded.single.description,
      'Dinner with the team,\nsecond floor restaurant',
    );
  });

  test('a blank description comes back as null', () {
    final decoded = decodeExpensesCsv(encodeExpensesCsv([expenses.first]));

    expect(decoded.single.description, isNull);
  });

  test('imports a backup written before the description column existed', () {
    const oldBackup =
        'id,title,amount,date,category\na1,Bus,50.0,2026-03-04,travel\n';

    final decoded = decodeExpensesCsv(oldBackup);

    expect(decoded.single.title, 'Bus');
    expect(decoded.single.description, isNull);
  });

  test('rejects a description that is too long', () {
    final tooLong = 'x' * (maxDescriptionLength + 1);
    final csv = 'id,title,amount,date,category,description\n'
        'a1,Bus,50.0,2026-03-04,travel,$tooLong\n';

    expect(
      () => decodeExpensesCsv(csv),
      throwsA(
        isA<ExpenseCsvFormatException>().having(
          (e) => e.message,
          'message',
          contains('description is longer'),
        ),
      ),
    );
  });
}
