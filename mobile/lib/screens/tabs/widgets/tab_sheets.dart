import 'package:checks_frontend/screens/quick_split/bill_entry/utils/currency_formatter.dart';
import 'package:checks_frontend/screens/recent_bills/models/recent_bill_model.dart';
import 'package:flutter/material.dart';

class TabBillSelectorSheet extends StatefulWidget {
  final List<RecentBillModel> bills;

  const TabBillSelectorSheet({super.key, required this.bills});

  @override
  State<TabBillSelectorSheet> createState() => _TabBillSelectorSheetState();
}

class _TabBillSelectorSheetState extends State<TabBillSelectorSheet> {
  final Set<int> _selectedBillIds = {};

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return SafeArea(
      child: Material(
        color: colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Add Bills to Trip',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children:
                      widget.bills.map((bill) {
                        return CheckboxListTile(
                          value: _selectedBillIds.contains(bill.id),
                          title: Text(bill.billName),
                          subtitle: Text(
                            '${bill.formattedDate} • ${CurrencyFormatter.formatCurrency(bill.total)}',
                          ),
                          onChanged:
                              (selected) => setState(() {
                                if (selected == true) {
                                  _selectedBillIds.add(bill.id);
                                } else {
                                  _selectedBillIds.remove(bill.id);
                                }
                              }),
                        );
                      }).toList(),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed:
                          _selectedBillIds.isEmpty
                              ? null
                              : () => Navigator.pop(
                                context,
                                _selectedBillIds.toList(),
                              ),
                      child: Text('Add ${_selectedBillIds.length}'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
