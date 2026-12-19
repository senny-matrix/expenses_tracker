import 'package:expense_tracker/models/date_filter.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

final _dateFormatter = DateFormat.yMMMd();

/// A row of chips that chooses which dates of expenses to show:
/// all, today, this week, this month, this year, or one picked calendar day.
class DateFilterBar extends StatelessWidget {
  const DateFilterBar({
    super.key,
    required this.selected,
    required this.onChanged,
    this.now,
  });

  /// The filter currently applied to the list.
  final DateFilter selected;

  /// Called with the filter the user chose.
  final ValueChanged<DateFilter> onChanged;

  /// Clock override for the date picker's bounds and starting day.
  /// Defaults to [DateTime.now]; tests pin it to keep the picker stable.
  final DateTime? now;

  Future<void> _pickDate(BuildContext context) async {
    final today = now ?? DateTime.now();
    final initial = selected.type == DateFilterType.day ? selected.day! : today;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(today.year + 1, 12, 31),
      helpText: 'Select expense date',
    );
    if (picked == null) {
      return; // The user cancelled the dialog.
    }
    onChanged(DateFilter.on(picked));
  }

  @override
  Widget build(BuildContext context) {
    final selectedDay = selected.type == DateFilterType.day
        ? selected.day
        : null;

    // A Wrap (rather than a horizontal scroll row) keeps every option,
    // including the date picker chip, visible without swiping.
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          _chip(
            label: 'All',
            icon: Icons.event_note_outlined,
            isSelected: selected.type == DateFilterType.all,
            onTap: () => onChanged(const DateFilter.all()),
          ),
          _chip(
            label: 'Today',
            icon: Icons.today_outlined,
            isSelected: selected.type == DateFilterType.today,
            onTap: () => onChanged(const DateFilter.today()),
          ),
          _chip(
            label: 'This week',
            icon: Icons.view_week_outlined,
            isSelected: selected.type == DateFilterType.thisWeek,
            onTap: () => onChanged(const DateFilter.thisWeek()),
          ),
          _chip(
            label: 'This month',
            icon: Icons.calendar_view_month_outlined,
            isSelected: selected.type == DateFilterType.thisMonth,
            onTap: () => onChanged(const DateFilter.thisMonth()),
          ),
          _chip(
            label: 'This year',
            icon: Icons.calendar_today_outlined,
            isSelected: selected.type == DateFilterType.thisYear,
            onTap: () => onChanged(const DateFilter.thisYear()),
          ),
          // Once a day has been picked the chip shows it; tapping it again
          // lets the user pick a different day.
          _chip(
            label: selectedDay == null
                ? 'Pick date'
                : _dateFormatter.format(selectedDay),
            icon: Icons.calendar_month_outlined,
            isSelected: selectedDay != null,
            onTap: () => _pickDate(context),
          ),
        ],
      ),
    );
  }

  Widget _chip({
    required String label,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return ChoiceChip(
      label: Text(label),
      avatar: Icon(icon, size: 18),
      // Keep the icon visible when selected; the highlight shows the state.
      showCheckmark: false,
      selected: isSelected,
      onSelected: (_) => onTap(),
    );
  }
}
