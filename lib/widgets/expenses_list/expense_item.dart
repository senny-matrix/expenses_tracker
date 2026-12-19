import 'package:expense_tracker/models/expense.dart';
import 'package:flutter/material.dart';

class ExpenseItem extends StatefulWidget {
  const ExpenseItem(this.expense, {super.key, this.onTap});

  final Expense expense;

  /// Called when the card is tapped - opens the edit form.
  final VoidCallback? onTap;

  @override
  State<ExpenseItem> createState() => _ExpenseItemState();
}

class _ExpenseItemState extends State<ExpenseItem> {
  /// Whether the optional description is currently shown.
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final expense = widget.expense;
    final theme = Theme.of(context);
    // The card uses the secondaryContainer color, so its text must use the
    // matching "on" color to stay readable.
    final cardTextColor = theme.colorScheme.onSecondaryContainer;

    return Card(
      // Clip so the tap ripple stays inside the rounded corners.
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 10
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      expense.title,
                      style: theme.textTheme.titleLarge
                          ?.copyWith(color: cardTextColor),
                    ),
                  ),
                  // A quiet hint that the card can be edited.
                  Icon(
                    Icons.edit_outlined,
                    size: 18,
                    color: cardTextColor.withValues(alpha: 0.5),
                  ),
                  // Only cards with a description get an expand button.
                  if (expense.hasDescription)
                    IconButton(
                      onPressed: () => setState(() => _expanded = !_expanded),
                      icon: Icon(
                        _expanded ? Icons.expand_less : Icons.expand_more,
                      ),
                      iconSize: 22,
                      visualDensity: VisualDensity.compact,
                      color: cardTextColor,
                      tooltip: _expanded
                          ? 'Hide description'
                          : 'Show description',
                    ),
                ],
              ),
              SizedBox(height: 4,),
              Row(children: [
                Text(
                  'TZS ${expense.amount.toStringAsFixed(2)}',
                  style: theme.textTheme.bodyMedium?.copyWith(color: cardTextColor),
                ),
                const Spacer(),
                Row(
                  children: [
                     Icon(categoryIcons[expense.category], color: cardTextColor),
                    const SizedBox(width: 8,),
                    Text(
                      expense.formattedDate,
                      style: theme.textTheme.bodyMedium?.copyWith(color: cardTextColor),
                    )
                  ],
                ),
              ],),
              if (expense.hasDescription)
                AnimatedSize(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeInOut,
                  alignment: Alignment.topLeft,
                  child: _expanded
                      ? Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            expense.description!,
                            style: theme.textTheme.bodyMedium
                                ?.copyWith(color: cardTextColor),
                          ),
                        )
                      : const SizedBox(width: double.infinity),
                ),

            ],
          ),
        ),
      ),
    );
  }
}
