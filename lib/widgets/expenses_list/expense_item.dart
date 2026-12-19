import 'package:expense_tracker/models/expense.dart';
import 'package:flutter/material.dart';

class ExpenseItem extends StatelessWidget {
  const ExpenseItem(this.expense, {super.key, this.onTap});

  final Expense expense;

  /// Called when the card is tapped - opens the edit form.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // The card uses the secondaryContainer color, so its text must use the
    // matching "on" color to stay readable.
    final cardTextColor = theme.colorScheme.onSecondaryContainer;

    return Card(
      // Clip so the tap ripple stays inside the rounded corners.
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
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
              ],)

            ],
          ),
        ),
      ),
    );
  }
}
