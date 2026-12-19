import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

/// The time slices the expense list can be narrowed down to.
enum DateFilterType { all, today, thisWeek, thisMonth, thisYear, day }

/// An immutable description of which expenses to show, based on their date.
///
/// A filter is just a half-open interval `[start, end)`: the start instant is
/// included and the end instant is not (for example today runs from 00:00
/// today up to, but not including, 00:00 tomorrow). All boundaries are local
/// calendar boundaries, so a 23:59 expense still belongs to that day.
@immutable
class DateFilter {
  const DateFilter._(this.type, {this.day});

  /// No filtering: every expense is shown.
  const DateFilter.all() : this._(DateFilterType.all);

  /// Expenses dated today (local time).
  const DateFilter.today() : this._(DateFilterType.today);

  /// Expenses from Monday to Sunday of the current week.
  const DateFilter.thisWeek() : this._(DateFilterType.thisWeek);

  /// Expenses in the current calendar month.
  const DateFilter.thisMonth() : this._(DateFilterType.thisMonth);

  /// Expenses in the current calendar year.
  const DateFilter.thisYear() : this._(DateFilterType.thisYear);

  /// Expenses on one particular calendar day. The time of day in [day] is
  /// ignored, so `DateTime(2026, 3, 15, 18, 45)` means the whole of 15 March.
  factory DateFilter.on(DateTime day) => DateFilter._(
    DateFilterType.day,
    day: DateTime(day.year, day.month, day.day),
  );

  final DateFilterType type;

  /// The selected day when [type] is [DateFilterType.day], otherwise null.
  final DateTime? day;

  /// The interval this filter covers, or null for [DateFilterType.all].
  ///
  /// [now] defaults to [DateTime.now] and exists so tests can pin "today".
  /// Day/month arithmetic goes through the [DateTime] constructor, which
  /// normalises overflow (day 32 becomes the 1st of the next month) and keeps
  /// local midnight intact across daylight-saving changes.
  (DateTime, DateTime)? range({DateTime? now}) {
    final current = now ?? DateTime.now();
    final today = DateTime(current.year, current.month, current.day);

    switch (type) {
      case DateFilterType.all:
        return null;
      case DateFilterType.today:
        return (today, DateTime(today.year, today.month, today.day + 1));
      case DateFilterType.thisWeek:
        // DateTime.monday == 1, so subtracting (weekday - 1) lands on Monday.
        final monday = DateTime(
          today.year,
          today.month,
          today.day - (today.weekday - DateTime.monday),
        );
        return (monday, DateTime(monday.year, monday.month, monday.day + 7));
      case DateFilterType.thisMonth:
        return (
          DateTime(today.year, today.month),
          DateTime(today.year, today.month + 1),
        );
      case DateFilterType.thisYear:
        return (DateTime(today.year), DateTime(today.year + 1));
      case DateFilterType.day:
        final selected = day!;
        return (
          DateTime(selected.year, selected.month, selected.day),
          DateTime(selected.year, selected.month, selected.day + 1),
        );
    }
  }

  /// Whether an expense dated [date] belongs to this filter.
  bool contains(DateTime date, {DateTime? now}) {
    final bounds = range(now: now);
    if (bounds == null) {
      return true;
    }
    final (start, end) = bounds;
    return !date.isBefore(start) && date.isBefore(end);
  }

  /// Human-readable name used in messages, e.g. `today` or `on Mar 15, 2026`.
  String describe() {
    switch (type) {
      case DateFilterType.all:
        return 'all time';
      case DateFilterType.today:
        return 'today';
      case DateFilterType.thisWeek:
        return 'this week';
      case DateFilterType.thisMonth:
        return 'this month';
      case DateFilterType.thisYear:
        return 'this year';
      case DateFilterType.day:
        return 'on ${DateFormat.yMMMd().format(day!)}';
    }
  }

  @override
  bool operator ==(Object other) =>
      other is DateFilter && other.type == type && other.day == day;

  @override
  int get hashCode => Object.hash(type, day);

  @override
  String toString() => 'DateFilter(${type.name}${day == null ? '' : ', $day'})';
}
