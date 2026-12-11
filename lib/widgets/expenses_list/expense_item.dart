import 'package:expense_tracker/models/expense.dart';
import 'package:flutter/material.dart';

class ExpenseItem extends StatelessWidget {
  const ExpenseItem(this.expense, {super.key});

  final Expense expense;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // The card uses the secondaryContainer color, so its text must use the
    // matching "on" color to stay readable.
    final cardTextColor = theme.colorScheme.onSecondaryContainer;

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 10
        ),
        child: Column(
          children: [
            Text(
              expense.title,
              style: theme.textTheme.titleMedium?.copyWith(
                color: cardTextColor,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 4,),
            Row(children: [
              Text(
                '\$${expense.amount.toStringAsFixed(2)}',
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
    );
  }
}
