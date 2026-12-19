import 'package:expense_tracker/models/date_filter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Wednesday 18 November 2026, mid-afternoon.
  final now = DateTime(2026, 11, 18, 15, 30);

  bool includes(DateFilter filter, DateTime date) =>
      filter.contains(date, now: now);

  group('DateFilter ranges', () {
    test('all accepts every date', () {
      const filter = DateFilter.all();
      expect(filter.range(now: now), isNull);
      expect(includes(filter, DateTime(1999, 1, 1)), isTrue);
      expect(includes(filter, DateTime(2099, 12, 31)), isTrue);
    });

    test('today covers 00:00 to 23:59:59.999 of the current day', () {
      const filter = DateFilter.today();
      expect(includes(filter, DateTime(2026, 11, 18)), isTrue);
      expect(includes(filter, DateTime(2026, 11, 18, 23, 59, 59, 999)), isTrue);
      expect(
        includes(filter, DateTime(2026, 11, 17, 23, 59, 59, 999)),
        isFalse,
      );
      expect(includes(filter, DateTime(2026, 11, 19)), isFalse);
    });

    test('this week runs from Monday to the following Monday', () {
      const filter = DateFilter.thisWeek();
      // 16 Nov 2026 is a Monday, 22 Nov a Sunday.
      expect(includes(filter, DateTime(2026, 11, 16)), isTrue);
      expect(includes(filter, DateTime(2026, 11, 22, 23, 59)), isTrue);
      expect(includes(filter, DateTime(2026, 11, 15, 23, 59)), isFalse);
      expect(includes(filter, DateTime(2026, 11, 23)), isFalse);
    });

    test('this week on a Sunday still means the week that started Monday', () {
      const filter = DateFilter.thisWeek();
      final sunday = DateTime(2026, 11, 22, 9);
      expect(filter.contains(DateTime(2026, 11, 16), now: sunday), isTrue);
      expect(filter.contains(DateTime(2026, 11, 15), now: sunday), isFalse);
      expect(filter.contains(DateTime(2026, 11, 23), now: sunday), isFalse);
    });

    test('this week crosses a month and year boundary', () {
      const filter = DateFilter.thisWeek();
      // Thursday 1 Jan 2026 belongs to the week starting Mon 29 Dec 2025.
      final newYear = DateTime(2026, 1, 1, 8);
      expect(filter.contains(DateTime(2025, 12, 29), now: newYear), isTrue);
      expect(
        filter.contains(DateTime(2026, 1, 4, 23, 59), now: newYear),
        isTrue,
      );
      expect(filter.contains(DateTime(2025, 12, 28), now: newYear), isFalse);
      expect(filter.contains(DateTime(2026, 1, 5), now: newYear), isFalse);
    });

    test('this month covers the whole calendar month', () {
      const filter = DateFilter.thisMonth();
      expect(includes(filter, DateTime(2026, 11, 1)), isTrue);
      expect(includes(filter, DateTime(2026, 11, 30, 23, 59)), isTrue);
      expect(includes(filter, DateTime(2026, 10, 31, 23, 59)), isFalse);
      expect(includes(filter, DateTime(2026, 12, 1)), isFalse);
    });

    test('this month handles December and February', () {
      const filter = DateFilter.thisMonth();

      final december = DateTime(2026, 12, 31, 20);
      expect(
        filter.contains(DateTime(2026, 12, 31, 23, 59), now: december),
        isTrue,
      );
      expect(filter.contains(DateTime(2027, 1, 1), now: december), isFalse);

      final february = DateTime(2028, 2, 10);
      expect(filter.contains(DateTime(2028, 2, 29, 12), now: february), isTrue);
      expect(filter.contains(DateTime(2028, 3, 1), now: february), isFalse);
    });

    test('this year covers 1 Jan to 31 Dec of the current year', () {
      const filter = DateFilter.thisYear();
      expect(includes(filter, DateTime(2026, 1, 1)), isTrue);
      expect(includes(filter, DateTime(2026, 12, 31, 23, 59)), isTrue);
      expect(includes(filter, DateTime(2025, 12, 31, 23, 59)), isFalse);
      expect(includes(filter, DateTime(2027, 1, 1)), isFalse);
    });

    test(
      'a particular date ignores the time of day and only matches that day',
      () {
        // Built with a time to prove it is normalised to midnight.
        final filter = DateFilter.on(DateTime(2026, 11, 18, 18, 45));
        expect(filter.day, DateTime(2026, 11, 18));
        expect(includes(filter, DateTime(2026, 11, 18)), isTrue);
        expect(includes(filter, DateTime(2026, 11, 18, 23, 59, 59)), isTrue);
        expect(includes(filter, DateTime(2026, 11, 17, 23, 59, 59)), isFalse);
        expect(includes(filter, DateTime(2026, 11, 19)), isFalse);
      },
    );
  });

  test('equality compares type and selected day', () {
    expect(const DateFilter.today(), const DateFilter.today());
    expect(const DateFilter.today() == const DateFilter.thisWeek(), isFalse);
    expect(
      DateFilter.on(DateTime(2026, 5, 1, 10)),
      DateFilter.on(DateTime(2026, 5, 1)),
    );
    expect(
      DateFilter.on(DateTime(2026, 5, 1)),
      isNot(DateFilter.on(DateTime(2026, 5, 2))),
    );
    expect(const DateFilter.all() == const DateFilter.today(), isFalse);
  });

  test('describe produces readable labels', () {
    expect(const DateFilter.all().describe(), 'all time');
    expect(const DateFilter.today().describe(), 'today');
    expect(const DateFilter.thisWeek().describe(), 'this week');
    expect(const DateFilter.thisMonth().describe(), 'this month');
    expect(const DateFilter.thisYear().describe(), 'this year');
    expect(DateFilter.on(DateTime(2026, 3, 15)).describe(), 'on Mar 15, 2026');
  });
}
