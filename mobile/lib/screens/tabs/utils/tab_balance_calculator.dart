import 'package:checks_frontend/screens/recent_bills/models/recent_bill_model.dart';

class TabNetBalance {
  final String from;
  final String to;
  final double amount;

  const TabNetBalance({
    required this.from,
    required this.to,
    required this.amount,
  });

  factory TabNetBalance.fromJson(Map<String, dynamic> json) {
    return TabNetBalance(
      from: (json['from'] as String? ?? '').trim(),
      to: (json['to'] as String? ?? '').trim(),
      amount: (json['amount'] as num?)?.toDouble() ?? 0,
    );
  }
}

/// Deterministic cent-accurate greedy settlement calculator reusing
/// [RecentBillModel.generateUSDPersonShares] as the single USD allocator.
class TabBalanceCalculator {
  static List<TabNetBalance> compute(
    List<RecentBillModel> bills, {
    String? fallbackPayerName,
  }) {
    final normalizedFallback = fallbackPayerName?.trim() ?? '';
    final nets = <String, int>{};
    final displayNames = <String, String>{};

    for (final bill in bills) {
      final explicitPayer = bill.paidByName?.trim() ?? '';
      final payerName =
          explicitPayer.isNotEmpty ? explicitPayer : normalizedFallback;
      if (payerName.isEmpty) continue;

      final payerKey = payerName.toLowerCase();
      final existingPayer = displayNames[payerKey];
      if (existingPayer == null ||
          (existingPayer == payerKey && payerName != payerKey)) {
        displayNames[payerKey] = payerName;
      }

      final usdShares = bill.generateUSDPersonShares();
      usdShares.forEach((person, amount) {
        final cents = (amount * 100).round();
        if (cents <= 0) return;
        final key = person.name.toLowerCase();
        nets[payerKey] = (nets[payerKey] ?? 0) + cents;
        nets[key] = (nets[key] ?? 0) - cents;
        final existing = displayNames[key];
        if (existing == null || (existing == key && person.name != key)) {
          displayNames[key] = person.name;
        }
      });
    }

    final creditors = <({String name, int amount})>[];
    final debtors = <({String name, int amount})>[];
    nets.forEach((key, net) {
      if (net >= 1) {
        creditors.add((name: displayNames[key] ?? key, amount: net));
      } else if (net <= -1) {
        debtors.add((name: displayNames[key] ?? key, amount: -net));
      }
    });

    creditors.sort((a, b) => b.amount.compareTo(a.amount));
    debtors.sort((a, b) => b.amount.compareTo(a.amount));

    final creditorAmounts = creditors.map((e) => e.amount).toList();
    final debtorAmounts = debtors.map((e) => e.amount).toList();

    final balances = <TabNetBalance>[];
    var ci = 0;
    var di = 0;
    while (ci < creditors.length && di < debtors.length) {
      final amt =
          creditorAmounts[ci] < debtorAmounts[di]
              ? creditorAmounts[ci]
              : debtorAmounts[di];
      if (amt > 0) {
        balances.add(
          TabNetBalance(
            from: debtors[di].name,
            to: creditors[ci].name,
            amount: amt / 100.0,
          ),
        );
      }
      creditorAmounts[ci] -= amt;
      debtorAmounts[di] -= amt;
      if (creditorAmounts[ci] == 0) ci++;
      if (debtorAmounts[di] == 0) di++;
    }

    return balances;
  }
}
