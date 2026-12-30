// Billington: Privacy-first receipt spliting
//     Copyright (C) 2025  Kruski Ko.
//     Email us: checkmateapp@duck.com
//
//     This program is free software: you can redistribute it and/or modify
//     it under the terms of the GNU General Public License as published by
//     the Free Software Foundation, either version 3 of the License, or
//     (at your option) any later version.
//
//     This program is distributed in the hope that it will be useful,
//     but WITHOUT ANY WARRANTY; without even the implied warranty of
//     MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
//     GNU General Public License for more details.
//
//     You should have received a copy of the GNU General Public License
//     along with this program.  If not, see <https://www.gnu.org/licenses/>.

import 'package:checks_frontend/models/tab.dart';
import 'package:checks_frontend/screens/quick_split/bill_entry/utils/currency_formatter.dart';
import 'package:checks_frontend/screens/quick_split/bill_entry/widgets/receipt_review_sheet.dart';
import 'package:checks_frontend/screens/recent_bills/models/recent_bill_manager.dart';
import 'package:checks_frontend/screens/settings/services/preferences_service.dart';
import 'package:checks_frontend/screens/tabs/tab_manager.dart';
import 'package:checks_frontend/screens/tabs/widgets/tab_sheets.dart';
import 'package:checks_frontend/screens/tabs/widgets/trip_add_expense_sheet.dart';
import 'package:checks_frontend/services/api_service.dart';
import 'package:checks_frontend/services/offline_receipt_queue.dart';
import 'package:checks_frontend/widgets/billington_pixel_card.dart';
import 'package:checks_frontend/widgets/offline_queue_banner.dart';
import 'package:checks_frontend/widgets/split_ways_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Zero-roster multi-payer trip dashboard backed directly by the server-authoritative
/// Phase 1 `GET /api/tabs/:id` response (all top-level balances are already in
/// `display_currency` and are NOT double-converted).
class TabDetailScreen extends StatefulWidget {
  final AppTab tab;
  final ApiService? apiService;
  final Map<String, dynamic>? initialRemoteTab;

  const TabDetailScreen({
    super.key,
    required this.tab,
    this.apiService,
    this.initialRemoteTab,
  });

  @override
  State<TabDetailScreen> createState() => _TabDetailScreenState();
}

class _TabDetailScreenState extends State<TabDetailScreen> {
  late final ApiService _apiService = widget.apiService ?? ApiService();
  final _tabManager = TabManager();
  final _billsManager = RecentBillsManager();

  late AppTab _currentTab;
  Map<String, dynamic>? _remoteTab;
  String _claimingName = '';
  bool _simplifiedMode = true;
  bool _isLoading = true;
  bool _isMutating = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _currentTab = widget.tab;
    _remoteTab = widget.initialRemoteTab;
    OfflineReceiptQueue.instance.load();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final prefs = PreferencesService();
    final saved = (await prefs.getDisplayName())?.trim() ?? '';
    if (mounted) {
      setState(() => _claimingName = saved);
    }
    if (widget.initialRemoteTab != null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }
    await _refresh();
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    setState(() {
      _isLoading = _remoteTab == null;
      _error = null;
    });

    if (_currentTab.id != null) {
      final refreshedLocal = await _tabManager.getTabById(_currentTab.id!);
      if (refreshedLocal != null) _currentTab = refreshedLocal;
    }

    if (_currentTab.backendId != null && _currentTab.accessToken != null) {
      try {
        final data = await _apiService.getTabData(
          _currentTab.backendId!,
          _currentTab.accessToken!,
        );
        if (!mounted) return;
        final serverCurrency =
            (data['display_currency'] as String? ?? _currentTab.displayCurrency)
                .toUpperCase();
        setState(() {
          _remoteTab = data;
          _currentTab = _currentTab.copyWith(
            name: (data['name'] as String?) ?? _currentTab.name,
            displayCurrency: serverCurrency,
          );
          _isLoading = false;
        });
        return;
      } on ApiException catch (e) {
        if (!mounted) return;
        setState(() {
          _error = e.message;
          _isLoading = false;
        });
        return;
      }
    }

    if (mounted) setState(() => _isLoading = false);
  }

  String get _displayCurrency =>
      (_remoteTab?['display_currency'] as String? ??
              _currentTab.displayCurrency)
          .toUpperCase();

  String _formatTabMoney(double value) =>
      CurrencyFormatter.formatCurrency(value, currencyCode: _displayCurrency);

  List<Map<String, dynamic>> get _bills =>
      ((_remoteTab?['bills'] as List<dynamic>?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();

  List<Map<String, dynamic>> get _ledgers =>
      ((_remoteTab?['person_ledgers'] as List<dynamic>?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();

  List<Map<String, dynamic>> get _payments =>
      ((_remoteTab?['payments'] as List<dynamic>?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();

  List<Map<String, dynamic>> get _activeBalances {
    final key = _simplifiedMode ? 'net_balances' : 'direct_balances';
    return ((_remoteTab?[key] as List<dynamic>?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
  }

  List<String> get _knownParticipants {
    final seen = <String>{};
    final out = <String>[];
    for (final ledger in _ledgers) {
      final name = (ledger['person_name'] as String? ?? '').trim();
      if (name.isNotEmpty && seen.add(name.toLowerCase())) out.add(name);
    }
    if (_claimingName.isNotEmpty && seen.add(_claimingName.toLowerCase())) {
      out.insert(0, _claimingName);
    }
    return out;
  }

  Future<String?> _ensureClaimingName() async {
    if (_claimingName.trim().isNotEmpty) return _claimingName.trim();
    final chosen = await _promptClaimingName();
    return chosen;
  }

  Future<String?> _promptClaimingName() async {
    final controller = TextEditingController(text: _claimingName);
    final result = await showDialog<String>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: const Text('Who are you claiming as?'),
            content: TextField(
              controller: controller,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(hintText: 'Your name'),
              onSubmitted: (v) => Navigator.pop(dialogContext, v.trim()),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed:
                    () => Navigator.pop(dialogContext, controller.text.trim()),
                child: const Text('Save'),
              ),
            ],
          ),
    );
    final trimmed = result?.trim() ?? '';
    if (trimmed.isEmpty) return null;
    await PreferencesService().saveDisplayName(trimmed);
    if (mounted) setState(() => _claimingName = trimmed);
    return trimmed;
  }

  Future<void> _openAddExpense({dynamic initialScan}) async {
    if (_currentTab.backendId == null || _currentTab.accessToken == null) {
      _showSnackBar('Sync this trip online before adding expenses.', isError: true);
      return;
    }
    HapticFeedback.mediumImpact();
    final updated = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder:
          (_) => TripAddExpenseSheet(
            tabId: _currentTab.backendId!,
            accessToken: _currentTab.accessToken!,
            localTabId: _currentTab.id,
            tabName: _currentTab.name,
            settlementCurrency: _displayCurrency,
            knownParticipants: _knownParticipants,
            defaultPaidBy: _claimingName,
            apiService: _apiService,
            initialScan: initialScan,
          ),
    );
    if (updated != null && mounted) {
      setState(() => _remoteTab = updated);
      _showSnackBar('Expense added to trip');
    }
  }

  Future<void> _parseQueuedScan(QueuedReceiptScan scan) async {
    try {
      final parsed = await OfflineReceiptQueue.instance.processScan(scan);
      if (!mounted) return;
      final confirmed = await showModalBottomSheet<dynamic>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => ReceiptReviewSheet(receipt: parsed),
      );
      if (confirmed != null && mounted) {
        await _openAddExpense(initialScan: confirmed);
      }
    } catch (e) {
      _showSnackBar(e.toString(), isError: true);
    }
  }

  Future<void> _toggleItemClaim(
    Map<String, dynamic> bill,
    Map<String, dynamic> item, {
    int? splitWays,
    bool setSplitOnly = false,
  }) async {
    if (_isMutating ||
        _currentTab.backendId == null ||
        _currentTab.accessToken == null) {
      return;
    }
    String personName = _claimingName;
    if (!setSplitOnly) {
      final ensured = await _ensureClaimingName();
      if (ensured == null) return;
      personName = ensured;
    }

    final billId = (bill['id'] as num?)?.toInt();
    final itemId = (item['id'] as num?)?.toInt();
    if (billId == null || itemId == null) return;

    setState(() => _isMutating = true);
    try {
      final updated = await _apiService.toggleTabBillItemClaim(
        tabId: _currentTab.backendId!,
        billId: billId,
        itemId: itemId,
        accessToken: _currentTab.accessToken!,
        personName: personName,
        splitWays: splitWays,
        setSplitOnly: setSplitOnly,
      );
      if (mounted) {
        HapticFeedback.selectionClick();
        setState(() => _remoteTab = updated);
      }
    } on ApiException catch (e) {
      _showSnackBar(e.message, isError: true);
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _splitUnclaimed(Map<String, dynamic> bill) async {
    if (_isMutating ||
        _currentTab.backendId == null ||
        _currentTab.accessToken == null) {
      return;
    }
    final billId = (bill['id'] as num?)?.toInt();
    if (billId == null) return;
    setState(() => _isMutating = true);
    try {
      final updated = await _apiService.splitTabBillUnclaimed(
        tabId: _currentTab.backendId!,
        billId: billId,
        accessToken: _currentTab.accessToken!,
        participants: _knownParticipants,
      );
      if (mounted) {
        HapticFeedback.mediumImpact();
        setState(() => _remoteTab = updated);
      }
    } on ApiException catch (e) {
      _showSnackBar(e.message, isError: true);
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _markBalancePaid(Map<String, dynamic> balance) async {
    if (_isMutating ||
        _currentTab.backendId == null ||
        _currentTab.accessToken == null) {
      return;
    }
    final from = balance['from'] as String? ?? '';
    final to = balance['to'] as String? ?? '';
    final amount = (balance['amount'] as num?)?.toDouble() ?? 0;
    if (from.isEmpty || to.isEmpty || amount <= 0) return;

    setState(() => _isMutating = true);
    try {
      final updated = await _apiService.createTabPayment(
        tabId: _currentTab.backendId!,
        accessToken: _currentTab.accessToken!,
        from: from,
        to: to,
        amount: amount,
      );
      if (mounted) {
        HapticFeedback.mediumImpact();
        setState(() => _remoteTab = updated);
        _showSnackBar('Marked $from → $to paid');
      }
    } on ApiException catch (e) {
      _showSnackBar(e.message, isError: true);
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _undoPayment(int paymentId) async {
    if (_isMutating ||
        _currentTab.backendId == null ||
        _currentTab.accessToken == null) {
      return;
    }
    setState(() => _isMutating = true);
    try {
      final updated = await _apiService.deleteTabPayment(
        tabId: _currentTab.backendId!,
        paymentId: paymentId,
        accessToken: _currentTab.accessToken!,
      );
      if (mounted) {
        setState(() => _remoteTab = updated);
        _showSnackBar('Payment undone');
      }
    } on ApiException catch (e) {
      _showSnackBar(e.message, isError: true);
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _removeRemoteBill(int billId) async {
    if (_currentTab.backendId == null || _currentTab.accessToken == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: const Text('Remove expense?'),
            content: const Text('This removes the expense from this trip.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Remove'),
              ),
            ],
          ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _apiService.removeBillFromTab(
        _currentTab.backendId!,
        billId,
        _currentTab.accessToken!,
      );
      await _refresh();
    } on ApiException catch (e) {
      _showSnackBar(e.message, isError: true);
    }
  }

  Future<void> _deleteTripLink() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: const Text('Delete shared trip link?'),
            content: Text(
              'This permanently deletes "${_currentTab.name}" and all its trip bills from the server.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(dialogContext).colorScheme.error,
                ),
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Delete trip'),
              ),
            ],
          ),
    );
    if (confirmed != true || !mounted) return;

    try {
      if (_currentTab.backendId != null && _currentTab.accessToken != null) {
        await _apiService.deleteRemoteTab(
          tabId: _currentTab.backendId!,
          accessToken: _currentTab.accessToken!,
        );
      }
      if (_currentTab.id != null) {
        await _tabManager.deleteTab(_currentTab.id!);
      }
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      _showSnackBar(e.message, isError: true);
    }
  }

  Future<void> _chooseDisplayCurrency() async {
    if (_currentTab.id == null) return;
    const currencies = ['USD', 'EUR', 'CHF', 'JPY', 'GBP', 'CAD', 'PEN', 'MXN'];
    final selected = await showModalBottomSheet<String>(
      context: context,
      builder:
          (sheetContext) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Settlement currency',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                for (final code in currencies)
                  ListTile(
                    title: Text(code),
                    trailing:
                        code == _displayCurrency
                            ? const Icon(Icons.check)
                            : null,
                    onTap: () => Navigator.pop(sheetContext, code),
                  ),
              ],
            ),
          ),
    );
    if (selected == null || selected == _displayCurrency) return;
    await PreferencesService().setTabDisplayCurrency(_currentTab.id!, selected);
    if (_currentTab.backendId != null && _currentTab.accessToken != null) {
      try {
        await _apiService.updateTabDisplayCurrency(
          _currentTab.backendId!,
          _currentTab.accessToken!,
          selected,
        );
      } on ApiException catch (e) {
        _showSnackBar(e.message, isError: true);
        return;
      }
    }
    await _refresh();
  }

  Future<void> _addSavedBill() async {
    final allBills = await _billsManager.getRecentBills();
    if (!mounted) return;
    if (allBills.isEmpty) {
      _showSnackBar('No saved bills available.', isError: true);
      return;
    }
    final selected = await showModalBottomSheet<List<int>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => TabBillSelectorSheet(bills: allBills),
    );
    if (selected != null && selected.isNotEmpty && _currentTab.id != null) {
      await _tabManager.addBillsToTab(_currentTab.id!, selected);
      await _refresh();
    }
  }

  void _shareTab() {
    if (_currentTab.shareUrl != null && _currentTab.shareUrl!.isNotEmpty) {
      SharePlus.instance.share(
        ShareParams(
          text:
              'Join "${_currentTab.name}" on Billington (no signup): ${_currentTab.shareUrl}',
        ),
      );
    }
  }

  Future<void> _openVenmo(String handle, double amount, String note) async {
    final clean = handle.trim().replaceFirst('@', '');
    if (clean.isEmpty) return;
    final uri = Uri(
      scheme: 'venmo',
      host: 'paycharge',
      queryParameters: {
        'txn': 'pay',
        'recipients': clean,
        'amount': amount.toStringAsFixed(2),
        'note': note,
      },
    );
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        return;
      }
    } catch (_) {}
    await Clipboard.setData(ClipboardData(text: handle));
    _showSnackBar('Copied $handle');
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor:
            isError
                ? Colors.orange.shade800
                : Theme.of(context).colorScheme.primary,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final totalAmount = (_remoteTab?['total_amount'] as num?)?.toDouble() ?? 0.0;
    final unclaimedCount =
        (_remoteTab?['unclaimed_item_count'] as num?)?.toInt() ?? 0;
    final unclaimedTotal =
        (_remoteTab?['unclaimed_total'] as num?)?.toDouble() ?? 0.0;

    return Scaffold(
      backgroundColor:
          isDark ? colorScheme.surface : const Color(0xFFF3F6F5),
      appBar: AppBar(
        title: Text(
          _currentTab.name,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          tooltip: 'Go back',
          onPressed: () => Navigator.pop(context, true),
        ),
        actions: [
          if (_currentTab.shareUrl != null)
            IconButton(
              icon: const Icon(Icons.ios_share),
              tooltip: 'Share trip link',
              onPressed: _shareTab,
            ),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'currency') _chooseDisplayCurrency();
              if (v == 'existing') _addSavedBill();
              if (v == 'delete') _deleteTripLink();
            },
            itemBuilder:
                (_) => const [
                  PopupMenuItem(
                    value: 'currency',
                    child: Text('Settlement currency'),
                  ),
                  PopupMenuItem(
                    value: 'existing',
                    child: Text('Add saved bill'),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text('Delete shared trip link'),
                  ),
                ],
          ),
        ],
      ),
      body:
          _isLoading
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                onRefresh: _refresh,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                  children: [
                    OfflineQueueBanner(
                      filterTabBackendId: _currentTab.backendId,
                      margin: const EdgeInsets.only(bottom: 12),
                      onParseScan: _parseQueuedScan,
                    ),
                    // Summary Card
                    PixelCard(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              PixelBadge(
                                label: 'Settled in $_displayCurrency',
                                backgroundColor: colorScheme.primary.withValues(
                                  alpha: 0.14,
                                ),
                                foregroundColor: colorScheme.primary,
                                borderColor: colorScheme.primary,
                                monospace: true,
                              ),
                              const Spacer(),
                              ActionChip(
                                visualDensity: VisualDensity.compact,
                                avatar: const Icon(Icons.person_outline, size: 16),
                                label: Text(
                                  _claimingName.isEmpty
                                      ? 'Set your name'
                                      : 'As $_claimingName',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                onPressed: _promptClaimingName,
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _formatTabMoney(totalAmount),
                            style: billingonMono(
                              fontSize: 32,
                              fontWeight: FontWeight.w800,
                              color: colorScheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${_bills.length} expense${_bills.length == 1 ? '' : 's'} · Share link with friends — no app required',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: BillingtonPalette.mutedInk(context),
                            ),
                          ),
                        ],
                      ),
                    ),

                    if (_error != null) ...[
                      const SizedBox(height: 10),
                      PixelCard(
                        padding: const EdgeInsets.all(12),
                        borderColor: colorScheme.error,
                        child: Text(
                          _error!,
                          style: TextStyle(color: colorScheme.error),
                        ),
                      ),
                    ],

                    if (unclaimedCount > 0) ...[
                      const SizedBox(height: 12),
                      PixelCard(
                        color:
                            isDark
                                ? BillingtonPalette.amberDark
                                : BillingtonPalette.amberLight,
                        borderColor: BillingtonPalette.amberBorder,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.warning_amber_rounded,
                              size: 20,
                              color: BillingtonPalette.amberBorder,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                '$unclaimedCount unclaimed item${unclaimedCount == 1 ? '' : 's'} (${_formatTabMoney(unclaimedTotal)}) — excluded from debts until claimed or split evenly.',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    // Who Owes Whom (Simplified <-> Direct)
                    if (_activeBalances.isNotEmpty ||
                        _ledgers.isNotEmpty ||
                        _payments.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      _buildSettlementCard(colorScheme),
                    ],

                    const SizedBox(height: 16),
                    Text(
                      'Expenses',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),

                    if (_bills.isEmpty)
                      PixelCard(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          children: [
                            Image.asset(
                              'assets/images/billy.png',
                              width: 60,
                              height: 60,
                              filterQuality: FilterQuality.none,
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              'No expenses yet',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Tap + Add Expense to scan a receipt or log an Uber.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                color: BillingtonPalette.mutedInk(context),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      for (final bill in _bills) _buildBillCard(bill, colorScheme),
                  ],
                ),
              ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddExpense,
        icon: const Icon(Icons.add),
        label: const Text(
          'Add Expense',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: BillingtonPalette.border(context), width: 1.5),
        ),
      ),
    );
  }

  Widget _buildSettlementCard(ColorScheme colorScheme) {
    final balances = _activeBalances;
    return PixelCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Who Owes Whom',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: true, label: Text('Simplified')),
                  ButtonSegment(value: false, label: Text('Direct')),
                ],
                selected: {_simplifiedMode},
                onSelectionChanged:
                    (s) => setState(() => _simplifiedMode = s.first),
                showSelectedIcon: false,
                style: const ButtonStyle(visualDensity: VisualDensity.compact),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (balances.isEmpty)
            Text(
              'All settled up!',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: colorScheme.primary,
              ),
            )
          else
            for (final bal in balances) _buildBalanceRow(bal, colorScheme),

          if (_payments.isNotEmpty) ...[
            const SizedBox(height: 10),
            const ReceiptRule(),
            const SizedBox(height: 10),
            Text(
              'Recorded Payments',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: BillingtonPalette.mutedInk(context),
              ),
            ),
            const SizedBox(height: 6),
            for (final p in _payments)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle, size: 15, color: Colors.green),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${p['from']} → ${p['to']}',
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                    Text(
                      _formatTabMoney((p['amount'] as num?)?.toDouble() ?? 0),
                      style: billingonMono(fontSize: 13),
                    ),
                    TextButton(
                      onPressed:
                          _isMutating
                              ? null
                              : () {
                                final id = (p['id'] as num?)?.toInt();
                                if (id != null) _undoPayment(id);
                              },
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                      child: const Text('Undo'),
                    ),
                  ],
                ),
              ),
          ],

          if (_ledgers.isNotEmpty) ...[
            const SizedBox(height: 10),
            const ReceiptRule(),
            const SizedBox(height: 10),
            Text(
              'Ledger (Paid · Had · Net)',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: BillingtonPalette.mutedInk(context),
              ),
            ),
            const SizedBox(height: 6),
            for (final row in _ledgers)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        row['person_name'] as String? ?? '',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      '${_formatTabMoney((row['paid'] as num?)?.toDouble() ?? 0)} · '
                      '${_formatTabMoney((row['ate'] as num?)?.toDouble() ?? 0)} · '
                      '${((row['net'] as num?)?.toDouble() ?? 0) >= 0 ? '+' : ''}'
                      '${_formatTabMoney((row['net'] as num?)?.toDouble() ?? 0)}',
                      style: billingonMono(
                        fontSize: 11.5,
                        color:
                            ((row['net'] as num?)?.toDouble() ?? 0) >= 0
                                ? colorScheme.primary
                                : Colors.orange.shade800,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildBalanceRow(Map<String, dynamic> bal, ColorScheme colorScheme) {
    final from = bal['from'] as String? ?? '';
    final to = bal['to'] as String? ?? '';
    final amount = (bal['amount'] as num?)?.toDouble() ?? 0.0;
    final replaces =
        ((bal['replaces'] as List<dynamic>?) ?? const [])
            .whereType<String>()
            .toList();
    final methods =
        ((bal['payment_methods'] as List<dynamic>?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .toList();
    final venmo = methods
        .where((m) => (m['name'] as String? ?? '').toLowerCase().contains('venmo'))
        .firstOrNull;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '$from → $to',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                _formatTabMoney(amount),
                style: billingonMono(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: colorScheme.primary,
                ),
              ),
            ],
          ),
          if (_simplifiedMode && replaces.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                'Combines: ${replaces.join(' · ')}',
                style: TextStyle(
                  fontSize: 11.5,
                  color: BillingtonPalette.mutedInk(context),
                ),
              ),
            ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              if (venmo != null &&
                  ((venmo['identifier'] as String?) ?? '').isNotEmpty)
                ActionChip(
                  visualDensity: VisualDensity.compact,
                  avatar: const Icon(Icons.open_in_new, size: 14),
                  label: Text('Pay ${venmo['identifier']}'),
                  onPressed:
                      () => _openVenmo(
                        venmo['identifier'] as String,
                        amount,
                        _currentTab.name,
                      ),
                ),
              OutlinedButton(
                onPressed: _isMutating ? null : () => _markBalancePaid(bal),
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                child: const Text('Mark Paid'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBillCard(Map<String, dynamic> bill, ColorScheme colorScheme) {
    final billId = (bill['id'] as num?)?.toInt();
    final name = bill['name'] as String? ?? 'Expense';
    final paidBy = bill['paid_by_name'] as String? ?? 'Unknown';
    final origCurrency = (bill['currency_code'] as String? ?? 'USD').toUpperCase();
    final origTotal = (bill['total'] as num?)?.toDouble() ?? 0.0;
    final cardOverride = (bill['card_override_total'] as num?)?.toDouble();
    final settlementTotal = (bill['settlement_total'] as num?)?.toDouble();
    final taxIncluded = bill['tax_included'] == true;
    final items =
        ((bill['items'] as List<dynamic>?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .toList();

    final hasUnclaimed = items.any((item) {
      final assignments =
          ((item['assignments'] as List<dynamic>?) ?? const [])
              .whereType<Map<String, dynamic>>();
      final totalPct = assignments.fold<double>(
        0.0,
        (sum, a) => sum + ((a['percentage'] as num?)?.toDouble() ?? 0.0),
      );
      return totalPct < 99.9;
    });

    return PixelCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'Paid by $paidBy',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: BillingtonPalette.mutedInk(context),
                          ),
                        ),
                        if (taxIncluded)
                          const PixelBadge(label: 'Tax incl.'),
                      ],
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    CurrencyFormatter.formatCurrency(
                      origTotal,
                      currencyCode: origCurrency,
                    ),
                    style: billingonMono(fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                  if (origCurrency != _displayCurrency &&
                      settlementTotal != null &&
                      settlementTotal > 0)
                    Text(
                      cardOverride != null && cardOverride > 0
                          ? '→ ${_formatTabMoney(cardOverride)} card'
                          : '→ ${_formatTabMoney(settlementTotal)}',
                      style: billingonMono(
                        fontSize: 11.5,
                        color: BillingtonPalette.mutedInk(context),
                      ),
                    ),
                ],
              ),
              if (billId != null)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Remove expense',
                  icon: const Icon(Icons.delete_outline, size: 18),
                  onPressed: () => _removeRemoteBill(billId),
                ),
            ],
          ),
          if (items.isNotEmpty) ...[
            const SizedBox(height: 10),
            const ReceiptRule(),
            const SizedBox(height: 6),
            for (final item in items) _buildBillItemRow(bill, item, origCurrency, colorScheme),
          ],
          if (hasUnclaimed && items.isNotEmpty) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _isMutating ? null : () => _splitUnclaimed(bill),
                icon: const Icon(Icons.balance, size: 16),
                label: const Text('Split unclaimed evenly'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBillItemRow(
    Map<String, dynamic> bill,
    Map<String, dynamic> item,
    String currency,
    ColorScheme colorScheme,
  ) {
    final itemName = item['name'] as String? ?? 'Item';
    final price = (item['price'] as num?)?.toDouble() ?? 0.0;
    final splitWays = ((item['split_ways'] as num?)?.toInt() ?? 1).clamp(1, 50);
    final assignments =
        ((item['assignments'] as List<dynamic>?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .toList();
    final claimedNames =
        assignments
            .map((a) => (a['person_name'] as String? ?? '').trim())
            .where((n) => n.isNotEmpty)
            .toList();
    final mine =
        _claimingName.isNotEmpty &&
        claimedNames.any(
          (n) => n.toLowerCase() == _claimingName.toLowerCase(),
        );
    final slots = splitWays > claimedNames.length ? splitWays : claimedNames.length;
    final effectiveSlots = slots < 1 ? 1 : slots;

    return InkWell(
      onTap: _isMutating ? null : () => _toggleItemClaim(bill, item),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        child: Row(
          children: [
            Icon(
              mine ? Icons.check_box : Icons.check_box_outline_blank,
              size: 20,
              color: mine ? colorScheme.primary : colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    itemName,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    claimedNames.isEmpty
                        ? 'Unclaimed · tap to grab spot'
                        : '${claimedNames.join(', ')} (${claimedNames.length}/$effectiveSlots)',
                    style: TextStyle(
                      fontSize: 11.5,
                      color:
                          claimedNames.isEmpty
                              ? BillingtonPalette.amberBorder
                              : BillingtonPalette.mutedInk(context),
                    ),
                  ),
                ],
              ),
            ),
            InkWell(
              onTap:
                  _isMutating
                      ? null
                      : () async {
                        final chosen = await showSplitWaysSheet(
                          context,
                          currentWays: effectiveSlots,
                          itemName: itemName,
                        );
                        if (chosen != null && mounted) {
                          await _toggleItemClaim(
                            bill,
                            item,
                            splitWays: chosen,
                            setSplitOnly: true,
                          );
                        }
                      },
              child: PixelBadge(
                label: formatSplitWaysBadge(effectiveSlots),
                monospace: true,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              CurrencyFormatter.formatCurrency(price, currencyCode: currency),
              style: billingonMono(fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}
