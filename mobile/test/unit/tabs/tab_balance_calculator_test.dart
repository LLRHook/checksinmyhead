import 'package:checks_frontend/screens/recent_bills/models/recent_bill_model.dart';
import 'package:checks_frontend/screens/tabs/utils/tab_balance_calculator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('simplifies multi-payer trip bills including non-app friends', () {
    final bills = [
      RecentBillModel(
        id: 1,
        billName: 'Dinner',
        participantNames: ['Alice', 'Bob', 'Carlos'],
        participantCount: 3,
        total: 120,
        date: DateTime(2026, 12, 27),
        subtotal: 120,
        tax: 0,
        tipAmount: 0,
        color: Colors.teal,
        paidByName: 'Alice',
      ),
      RecentBillModel(
        id: 2,
        billName: 'Uber',
        participantNames: ['Alice', 'Bob', 'Carlos'],
        participantCount: 3,
        total: 60,
        date: DateTime(2026, 12, 28),
        subtotal: 60,
        tax: 0,
        tipAmount: 0,
        color: Colors.blue,
        paidByName: 'Carlos',
      ),
    ];

    final balances = TabBalanceCalculator.compute(bills);
    expect(balances, hasLength(1));
    expect(balances.first.from, 'Bob');
    expect(balances.first.to, 'Alice');
    expect(balances.first.amount, 60.0);
  });

  test('normalizes foreign currency bills to USD before netting', () {
    final bills = [
      RecentBillModel(
        id: 1,
        billName: 'Paris Cafe',
        participantNames: ['Alice', 'Bob'],
        participantCount: 2,
        total: 80,
        date: DateTime(2026, 12, 28),
        subtotal: 80,
        tax: 0,
        tipAmount: 0,
        color: Colors.teal,
        currencyCode: 'EUR',
        usdExchangeRate: 1.25,
        paidByName: 'Alice',
      ),
    ];

    final balances = TabBalanceCalculator.compute(bills);
    expect(balances, hasLength(1));
    expect(balances.first.from, 'Bob');
    expect(balances.first.to, 'Alice');
    expect(balances.first.amount, 50.0);
  });

  test('returns empty list when payer paid only their own share', () {
    final bills = [
      RecentBillModel(
        id: 1,
        billName: 'Solo coffee',
        participantNames: ['Alice'],
        participantCount: 1,
        total: 6.50,
        date: DateTime(2026, 12, 28),
        subtotal: 6.50,
        tax: 0,
        tipAmount: 0,
        color: Colors.teal,
        paidByName: 'Alice',
      ),
    ];

    expect(TabBalanceCalculator.compute(bills), isEmpty);
  });
}
