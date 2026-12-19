import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:expense_tracker/models/expense.dart';

final formatter = DateFormat.yMd();

class NewExpense extends StatefulWidget {
  const NewExpense({super.key, required this.onSubmit, this.expense});

  /// Called with the finished expense. When [expense] is set, this is the
  /// edited expense and keeps its id; otherwise it is a brand-new one.
  final void Function(Expense expense) onSubmit;

  /// The expense being edited, or null when adding a new expense.
  final Expense? expense;

  @override
  State<NewExpense> createState() => _NewExpenseState();
}

class _NewExpenseState extends State<NewExpense> {
  final _titleController = TextEditingController();
  final _amountController = TextEditingController();
  final _descriptionController = TextEditingController();
  DateTime? _selectedDate;
  Category _selectedCategory = Category.leisure;

  bool get _isEditing => widget.expense != null;

  @override
  void initState() {
    super.initState();
    final expense = widget.expense;
    if (expense != null) {
      // Edit mode: start with the values already stored.
      _titleController.text = expense.title;
      _amountController.text = _formatAmount(expense.amount);
      _descriptionController.text = expense.description ?? '';
      _selectedDate = expense.date;
      _selectedCategory = expense.category;
    }
  }

  /// 19.99 -> '19.99', but 1000.0 -> '1000' (no pointless '.0' in the field).
  String _formatAmount(double amount) {
    return amount == amount.roundToDouble()
        ? amount.toStringAsFixed(0)
        : amount.toString();
  }

  void _presentDatePicker() async {
    final now = DateTime.now();
    final firstDate = DateTime(now.year - 1, now.month, now.day);
    final pickedDated = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: firstDate,
      lastDate: now,
    );

    // This will not be executed until we get the data above
    setState(() {
      _selectedDate = pickedDated;
    });
  }

  void _showDialog() {
    if (Platform.isIOS) {
      showCupertinoDialog(context: context, builder: (ctx) =>
          CupertinoAlertDialog(
            title: const Text('Invalid Input'),
            content: Text(
              'Please make sure valid title, amount date and category was entered.',
            ),
            actions: [
              CupertinoDialogAction(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('OK'),
              ),
            ],
          ));
    } else {
      showDialog(
        context: context,
        builder: (ctx) =>
            AlertDialog(
              title: const Text('Invalid Input'),
              content: Text(
                'Please make sure valid title, amount date and category was entered.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('OK'),
                ),
              ],
            ),
      );
    }
  }

  void _submitExpenseData() {
    // double.tryParse('Hello') will return null
    // double.tryParse('3.14') will return 3.14
    final enteredAmount = double.tryParse(_amountController.text);
    final amountIsInvalid = enteredAmount == null || enteredAmount <= 0;
    if (_titleController.text.trim().isEmpty ||
        amountIsInvalid ||
        _selectedDate == null) {
      // Show error message

      _showDialog();
      return;
    }

    final description = _descriptionController.text.trim();

    widget.onSubmit(
      Expense(
        // Keep the id when editing so the row is updated, not duplicated.
        id: widget.expense?.id,
        title: _titleController.text.trim(),
        amount: enteredAmount,
        date: _selectedDate!,
        category: _selectedCategory,
        // A blank description is stored as null ("no description").
        description: description.isEmpty ? null : description,
      ),
    );

    Navigator.pop(context);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  // The date text and its icon button share whatever width the row is
  // given. Flexible + ellipsis lets the text shrink instead of overflowing
  // when space is tight (narrow phones, long localized date formats).
  Widget _buildDatePickerRow() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Flexible(
          child: Text(
            _selectedDate == null
                ? 'No date selected'
                : formatter.format(_selectedDate!),
            overflow: TextOverflow.ellipsis,
            softWrap: false,
          ),
        ),
        IconButton(
          onPressed: _presentDatePicker,
          icon: const Icon(Icons.calendar_month),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final keyboardSpace = MediaQuery.of(context).viewInsets.bottom;

    return LayoutBuilder(builder: (ctx, constraints){
      final width = constraints.maxWidth;

      return SizedBox(
      height: double.infinity,
      child: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 48, 16, keyboardSpace + 16),
          child: Column(
            children: [
              if (_isEditing) ...[
                Text(
                  'Edit Expense',
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
              ],
              if (width >= 600)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                  Expanded(
                    child: TextField(
                      controller: _titleController,
                      maxLength: 50,
                      keyboardType: TextInputType.text, //default so not necessary
                      decoration: const InputDecoration(label: Text('Title')),
                    ),
                  ),
                  SizedBox(width: 24,),
                  Expanded(
                    child: TextField(
                      controller: _amountController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        label: Text('Amount'),
                        prefixText: 'TZS ',
                      ),
                    ),
                  ),
                ],)
              else
              TextField(
                controller: _titleController,
                maxLength: 50,
                keyboardType: TextInputType.text, //default so not necessary
                decoration: const InputDecoration(label: Text('Title')),
              ),
              if (width >= 600)
                Row(
                  children: [
                    DropdownButton(
                      value: _selectedCategory,
                      items: Category.values
                          .map(
                            (category) => DropdownMenuItem(
                          value: category,
                          child: Text(category.name.toUpperCase()),
                        ),
                      )
                          .toList(),
                      onChanged: (value) {
                        if (value == null) {
                          return;
                        }
                        setState(() {
                          _selectedCategory = value;
                        });
                      },
                    ),
                    SizedBox(width: 24,),
                    Expanded(child: _buildDatePickerRow()),
                  ],
                )
              else
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _amountController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        label: Text('Amount'),
                        prefixText: 'TZS ',
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(child: _buildDatePickerRow()),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _descriptionController,
                maxLength: maxDescriptionLength,
                maxLines: 3,
                minLines: 1,
                keyboardType: TextInputType.multiline,
                decoration: const InputDecoration(
                  label: Text('Description (optional)'),
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 8),
              if(width >= 600)
                Row(
                  children: [
                    const Spacer(),
                    TextButton(
                      onPressed: () {
                        Navigator.pop(context);
                      },
                      child: const Text('Cancel'),
                    ),
                    ElevatedButton(
                      onPressed: _submitExpenseData,
                      child: Text(_isEditing ? 'Save Changes' : 'Save Expense'),
                    ),
                  ],
                )
              else
              Column(
                children: [
                  // On narrow screens the dropdown gets its own row so the
                  // category text can truncate instead of squeezing the
                  // buttons (or being squeezed down to nothing).
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButton(
                          value: _selectedCategory,
                          isExpanded: true,
                          items: Category.values
                              .map(
                                (category) => DropdownMenuItem(
                                  value: category,
                                  child: Text(category.name.toUpperCase()),
                                ),
                              )
                              .toList(),
                          onChanged: (value) {
                            if (value == null) {
                              return;
                            }
                            setState(() {
                              _selectedCategory = value;
                            });
                          },
                        ),
                      ),
                    ],
                  ),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    children: [
                      TextButton(
                        onPressed: () {
                          Navigator.pop(context);
                        },
                        child: const Text('Cancel'),
                      ),
                      ElevatedButton(
                        onPressed: _submitExpenseData,
                        child: Text(_isEditing ? 'Save Changes' : 'Save Expense'),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    });
  }
}
