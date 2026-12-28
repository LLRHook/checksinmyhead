import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:checks_frontend/models/tab.dart';
import 'package:checks_frontend/screens/tabs/tab_manager.dart';
import 'package:checks_frontend/screens/recent_bills/models/recent_bill_manager.dart';
import 'package:checks_frontend/screens/recent_bills/models/recent_bill_model.dart';
import 'package:checks_frontend/screens/recent_bills/billDetails/bill_details_screen.dart';
import 'package:checks_frontend/screens/quick_split/bill_entry/utils/currency_formatter.dart';
import 'package:checks_frontend/screens/quick_split/bill_entry/bill_entry_screen.dart';
import 'package:checks_frontend/screens/quick_split/item_assignment/utils/color_utils.dart';
import 'package:checks_frontend/screens/quick_split/participant_selection/participant_selection_sheet.dart';
import 'package:checks_frontend/screens/tabs/utils/tab_balance_calculator.dart';
import 'package:checks_frontend/screens/tabs/widgets/tab_cards.dart';
import 'package:checks_frontend/screens/tabs/widgets/tab_sheets.dart';
import 'package:checks_frontend/models/person.dart';
import 'package:checks_frontend/services/api_service.dart';
import 'package:checks_frontend/screens/settings/services/preferences_service.dart';
import 'package:checks_frontend/database/database.dart' hide Tab;
import 'package:checks_frontend/database/database_provider.dart';
import 'package:drift/drift.dart' show Value;
import 'package:share_plus/share_plus.dart';

class TabDetailScreen extends StatefulWidget {
  final AppTab tab;

  const TabDetailScreen({super.key, required this.tab});

  @override
  State<TabDetailScreen> createState() => _TabDetailScreenState();
}

class _TabDetailScreenState extends State<TabDetailScreen> {
  final _billsManager = RecentBillsManager();
  final _tabManager = TabManager();
  final _apiService = ApiService();
  List<RecentBillModel> _allBills = [];
  List<RecentBillModel> _tabBills = [];
  List<SettlementResponse> _settlements = [];
  List<TabMemberResponse> _members = [];
  List<TabNetBalance> _remoteNetBalances = [];
  String? _savedDisplayName;
  bool _isLoading = true;
  bool _isFinalizing = false;
  bool _isRetryingInvite = false;
  double _usdToDisplayRate = 1;
  String _rateCurrency = 'USD';
  late AppTab _currentTab;

  @override
  void initState() {
    super.initState();
    _currentTab = widget.tab;
    _loadBills();
  }

  @override
  void dispose() {
    super.dispose();
  }

  String _formatCurrency(double value) {
    return CurrencyFormatter.formatCurrency(
      value *
          (_rateCurrency == _currentTab.displayCurrency
              ? _usdToDisplayRate
              : 1),
      currencyCode:
          _rateCurrency == _currentTab.displayCurrency
              ? _currentTab.displayCurrency
              : 'USD',
    );
  }

  List<TabNetBalance> get _effectiveNetBalances {
    if (_remoteNetBalances.isNotEmpty) return _remoteNetBalances;
    final creatorMember =
        _members.where((m) => m.role == 'creator').firstOrNull;
    final fallbackPayer =
        creatorMember?.displayName ??
        (_currentTab.isCreator ? _savedDisplayName : null);
    return TabBalanceCalculator.compute(
      _tabBills,
      fallbackPayerName: fallbackPayer,
    );
  }

  Future<void> _loadBills() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    final prefsService = PreferencesService();
    _savedDisplayName = (await prefsService.getDisplayName())?.trim();

    // Refresh tab from DB to get latest data (e.g. shareUrl after sync)
    if (_currentTab.id != null) {
      final refreshed = await _tabManager.getTabById(_currentTab.id!);
      if (refreshed != null) {
        _currentTab = refreshed;
      }
    }

    var remoteBalances = <TabNetBalance>[];
    if (_currentTab.id != null &&
        _currentTab.backendId != null &&
        _currentTab.accessToken != null) {
      try {
        final remoteTab = await _apiService.getTabData(
          _currentTab.backendId!,
          _currentTab.accessToken!,
        );
        final rawBalances = remoteTab['net_balances'];
        if (rawBalances is List) {
          remoteBalances =
              rawBalances
                  .whereType<Map<String, dynamic>>()
                  .map(TabNetBalance.fromJson)
                  .where(
                    (b) =>
                        b.from.isNotEmpty && b.to.isNotEmpty && b.amount >= 0.01,
                  )
                  .toList();
        }
        final memberNamesById = <int, String>{};
        final rawMembers = remoteTab['members'];
        if (rawMembers is List) {
          for (final m in rawMembers.whereType<Map<String, dynamic>>()) {
            final id = (m['id'] as num?)?.toInt();
            final name = (m['display_name'] as String?)?.trim() ?? '';
            if (id != null && name.isNotEmpty) {
              memberNamesById[id] = name;
            }
          }
        }
        final remoteBills = remoteTab['bills'];
        if (remoteBills is List) {
          final detachedIds = await prefsService.getDetachedRemoteBillIds(
            _currentTab.id!,
          );
          final syncedBillIds = await _billsManager.importRemoteTabBills(
            _currentTab.backendId!,
            remoteBills,
            memberNamesById: memberNamesById,
            detachedRemoteBillIds: detachedIds,
          );
          await DatabaseProvider.db.updateTab(
            _currentTab.id!,
            TabsCompanion(billIds: Value(syncedBillIds.join(','))),
          );
          final refreshed = await _tabManager.getTabById(_currentTab.id!);
          if (refreshed != null) _currentTab = refreshed;
        }
      } on ApiException {
        // Preserve the last cached dashboard while the trip is offline.
      }
    }

    final allBills = await _billsManager.getRecentBills();
    final tabBills =
        allBills
            .where((bill) => _currentTab.billIds.contains(bill.id))
            .toList();

    await _loadDisplayCurrencyRate();

    await _loadSettlements();
    await _loadMembers();

    if (mounted) {
      setState(() {
        _allBills = allBills;
        _tabBills = tabBills;
        _remoteNetBalances = remoteBalances;
        _isLoading = false;
      });
    }
  }

  Future<void> _loadDisplayCurrencyRate() async {
    final currency = _currentTab.displayCurrency.toUpperCase();
    if (currency == 'USD') {
      _usdToDisplayRate = 1;
      _rateCurrency = 'USD';
      return;
    }
    try {
      final rate = await _apiService.getCurrencyRate('USD', currency);
      _usdToDisplayRate = rate;
      _rateCurrency = currency;
    } catch (_) {
      _usdToDisplayRate = 1;
      _rateCurrency = 'USD';
    }
  }

  Future<void> _loadMembers() async {
    if (_currentTab.backendId == null || _currentTab.accessToken == null) {
      return;
    }

    try {
      final members = await _apiService.getTabMembers(
        _currentTab.backendId!,
        _currentTab.accessToken!,
      );

      if (mounted) {
        setState(() => _members = members);
      }
    } on ApiException {
      // Members are non-critical; silently fail
    }
  }

  Future<void> _loadSettlements() async {
    if (_currentTab.backendId == null || _currentTab.accessToken == null) {
      return;
    }
    if (!_currentTab.isFinalized) return;

    try {
      final settlements = await _apiService.getSettlements(
        _currentTab.backendId!,
        _currentTab.accessToken!,
      );

      if (mounted) {
        setState(() => _settlements = settlements);
      }
    } on ApiException {
      // Settlements are non-critical; silently fail
    }
  }

  bool get _canFinalize {
    if (!_currentTab.isSynced) return false;
    if (_currentTab.isFinalized) return false;
    if (_tabBills.isEmpty && !_currentTab.isRemote) return false;
    // If tab has members, only the creator can finalize
    if (_members.isNotEmpty && !_currentTab.isCreator) return false;
    return true;
  }

  Future<void> _finalizeTab() async {
    if (!_canFinalize || _currentTab.id == null) return;

    // Show settlement preview / confirmation
    final personTotals = _calculatePersonTotals();
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder:
          (context) => TabFinalizeConfirmSheet(
            personTotals: personTotals,
            netBalances: _effectiveNetBalances,
          ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isFinalizing = true);

    final success = await _tabManager.finalizeTab(_currentTab.id!);

    if (mounted) {
      setState(() => _isFinalizing = false);

      if (success) {
        _showSnackBar('Tab finalized');
        await _loadBills();
      } else {
        _showSnackBar('Failed to finalize tab', isError: true);
      }
    }
  }

  Future<void> _toggleSettlementPaid(SettlementResponse settlement) async {
    if (_currentTab.backendId == null || _currentTab.accessToken == null) {
      return;
    }

    try {
      await _apiService.updateSettlement(
        _currentTab.backendId!,
        settlement.id,
        _currentTab.accessToken!,
        !settlement.paid,
        memberToken: _currentTab.memberToken,
      );

      if (mounted) {
        await _loadSettlements();
      }
    } on ApiException {
      // Toggle failed; silently fail
    }
  }

  Future<void> _addBillsToTab() async {
    HapticFeedback.mediumImpact();

    final availableBills =
        _allBills
            .where(
              (bill) =>
                  !_currentTab.billIds.contains(bill.id) &&
                  !(bill.shareUrl?.startsWith('billington://tab/') ?? false),
            )
            .toList();

    if (availableBills.isEmpty) {
      _showSnackBar('No bills available to add', isError: true);
      return;
    }

    final selectedBills = await showModalBottomSheet<List<int>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => TabBillSelectorSheet(bills: availableBills),
    );

    if (selectedBills != null &&
        selectedBills.isNotEmpty &&
        _currentTab.id != null &&
        mounted) {
      final synced = await _tabManager.addBillsToTab(
        _currentTab.id!,
        selectedBills,
      );
      await _loadBills();

      _showSnackBar(
        synced
            ? 'Added ${selectedBills.length} bill${selectedBills.length == 1 ? '' : 's'}'
            : 'Saved locally, but could not sync every bill. Check your connection.',
        isError: !synced,
      );
    }
  }

  Future<void> _leaveTab() async {
    if (_currentTab.id == null || _currentTab.isCreator) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Leave tab?'),
            content: Text(
              'You will stop receiving updates for "${_currentTab.name}" on this device.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Leave'),
              ),
            ],
          ),
    );
    if (confirmed != true || !mounted) return;
    final left = await _tabManager.leaveTab(_currentTab.id!);
    if (!mounted) return;
    if (left) {
      Navigator.pop(context, true);
    } else {
      _showSnackBar(
        'Could not leave this tab. Check your connection.',
        isError: true,
      );
    }
  }

  Future<void> _addReceiptToTab() async {
    HapticFeedback.mediumImpact();
    final colors = ColorUtils.getParticipantColors();
    final seen = <String>{};
    final seededParticipants = <Person>[];
    void addSeed(String rawName) {
      final name = rawName.trim();
      if (name.isEmpty || !seen.add(name.toLowerCase())) return;
      seededParticipants.add(
        Person(name: name, color: colors[seededParticipants.length % colors.length]),
      );
    }

    for (final member in _members) {
      addSeed(member.displayName);
    }
    for (final bill in _tabBills) {
      for (final name in bill.participantNames) {
        addSeed(name);
      }
      if (bill.paidByName != null) {
        addSeed(bill.paidByName!);
      }
    }

    final selectedParticipants = await pickParticipantsSheet(
      context,
      initialParticipants: seededParticipants,
    );
    if (selectedParticipants == null ||
        selectedParticipants.isEmpty ||
        !mounted) {
      return;
    }

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (context) => BillEntryScreen(
              participants: selectedParticipants,
              tab: _currentTab,
            ),
      ),
    );
    if (mounted) await _loadBills();
  }

  Future<void> _removeBill(int billId) async {
    if (_currentTab.id == null) return;
    await _tabManager.removeBillFromTab(_currentTab.id!, billId);
    await _loadBills();
  }

  Future<void> _chooseDisplayCurrency() async {
    if (_currentTab.id == null) return;
    const currencies = {
      'USD': 'US Dollar',
      'EUR': 'Euro',
      'GBP': 'British Pound',
      'CAD': 'Canadian Dollar',
      'AUD': 'Australian Dollar',
      'MXN': 'Mexican Peso',
      'BRL': 'Brazilian Real',
      'JPY': 'Japanese Yen',
      'CNY': 'Chinese Yuan',
      'INR': 'Indian Rupee',
      'CHF': 'Swiss Franc',
    };

    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder:
          (sheetContext) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Tab display currency',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                ),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children:
                        currencies.entries.map((entry) {
                          final isSelected =
                              entry.key == _currentTab.displayCurrency;
                          return ListTile(
                            title: Text(entry.value),
                            leading: SizedBox(
                              width: 48,
                              child: Text(
                                entry.key,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            trailing:
                                isSelected
                                    ? const Icon(Icons.check, size: 18)
                                    : null,
                            onTap: () => Navigator.pop(sheetContext, entry.key),
                          );
                        }).toList(),
                  ),
                ),
              ],
            ),
          ),
    );

    if (selected == null || selected == _currentTab.displayCurrency) return;
    await PreferencesService().setTabDisplayCurrency(_currentTab.id!, selected);
    if (_currentTab.backendId != null && _currentTab.accessToken != null) {
      try {
        await _apiService.updateTabDisplayCurrency(
          _currentTab.backendId!,
          _currentTab.accessToken!,
          selected,
          memberToken: _currentTab.memberToken,
        );
      } on ApiException {
        if (mounted) {
          _showSnackBar(
            'Saved on this device, but could not sync the tab currency.',
            isError: true,
          );
        }
      }
    }
    if (!mounted) return;
    setState(() {
      _currentTab = _currentTab.copyWith(displayCurrency: selected);
    });
    await _loadDisplayCurrencyRate();
    if (mounted) setState(() {});
    _showSnackBar('Tab totals will display in $selected');
  }

  void _shareTab() {
    if (_currentTab.shareUrl != null) {
      SharePlus.instance.share(
        ShareParams(
          text:
              'Check out "${_currentTab.name}" on Billington: ${_currentTab.shareUrl}',
        ),
      );
    }
  }

  Future<void> _retryInviteSetup() async {
    if (_currentTab.id == null || _isRetryingInvite) return;
    setState(() => _isRetryingInvite = true);

    final displayName = await PreferencesService().getDisplayName();
    final refreshed = await _tabManager.retryTabSync(
      _currentTab.id!,
      creatorDisplayName: displayName,
    );

    if (!mounted) return;
    setState(() {
      _isRetryingInvite = false;
      if (refreshed != null) _currentTab = refreshed;
    });
    if (_currentTab.shareUrl != null) {
      _showSnackBar('Invite link ready');
    } else {
      _showSnackBar(
        'Could not create an invite link. Check your connection.',
        isError: true,
      );
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;

    final colorScheme = Theme.of(context).colorScheme;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isError ? Icons.info_outline : Icons.check_circle,
              color: Colors.white,
              size: 18,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        backgroundColor: isError ? Colors.orange.shade700 : colorScheme.primary,
      ),
    );
  }

  double _calculateTotal() {
    return _tabBills.fold(0.0, (sum, bill) => sum + bill.usdTotal);
  }

  // Known limitation: Person equality uses both name and color, so the same
  // person with different colors across bills appears as separate entries.
  // We mitigate this by aggregating on lowercase name below.
  Map<String, double> _calculatePersonTotals() {
    final Map<String, double> personTotals = {};
    final Map<String, String> nameMapping = {};

    for (final bill in _tabBills) {
      final billShares = bill.generateUSDPersonShares();

      billShares.forEach((person, amount) {
        final nameLower = person.name.toLowerCase();

        if (!nameMapping.containsKey(nameLower)) {
          nameMapping[nameLower] = person.name;
        }

        final displayName = nameMapping[nameLower]!;
        personTotals[displayName] = (personTotals[displayName] ?? 0.0) + amount;
      });
    }

    return personTotals;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final brightness = Theme.of(context).brightness;

    return Scaffold(
      backgroundColor:
          brightness == Brightness.dark ? colorScheme.surface : Colors.grey[50],
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _currentTab.name,
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            if (_currentTab.isFinalized) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.green.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Finalized',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Colors.green.shade700,
                  ),
                ),
              ),
            ],
          ],
        ),
        centerTitle: true,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          tooltip: 'Go back',
          onPressed: () {
            HapticFeedback.selectionClick();
            Navigator.pop(context, true);
          },
        ),
        actions: [
          if (_currentTab.shareUrl != null)
            IconButton(
              icon: const Icon(Icons.share_outlined),
              tooltip: 'Share tab',
              onPressed: _shareTab,
            ),
          if (!_currentTab.isFinalized)
            PopupMenuButton<String>(
              tooltip: 'More tab actions',
              onSelected: (value) {
                if (value == 'existing') _addBillsToTab();
                if (value == 'currency') _chooseDisplayCurrency();
                if (value == 'finalize') _finalizeTab();
                if (value == 'leave') _leaveTab();
              },
              itemBuilder:
                  (context) => [
                    PopupMenuItem(
                      value: 'currency',
                      child: Text('Set display currency'),
                    ),
                    PopupMenuItem(
                      value: 'existing',
                      child: Text('Add existing bill'),
                    ),
                    if (_canFinalize)
                      PopupMenuItem(
                        value: 'finalize',
                        child: Text('Finalize tab'),
                      ),
                    if (_currentTab.isRemote && !_currentTab.isCreator)
                      PopupMenuItem(value: 'leave', child: Text('Leave tab')),
                  ],
            ),
        ],
      ),
      body:
          _isLoading
              ? Center(
                child: CircularProgressIndicator(color: colorScheme.primary),
              )
              : _tabBills.isEmpty
              ? _buildEmptyState()
              : Column(
                children: [
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: _loadBills,
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.only(bottom: 100),
                        children: [
                          if (_tabBills.isNotEmpty)
                            TabTotalCard(
                              total: _calculateTotal(),
                              billCount: _tabBills.length,
                              formatCurrency: _formatCurrency,
                              canFinalize: _canFinalize,
                              isFinalizing: _isFinalizing,
                              onFinalize: _finalizeTab,
                            ),
                          if (_members.isNotEmpty)
                            TabMembersCard(members: _members),
                          if (_effectiveNetBalances.isNotEmpty)
                            TabNetBalancesCard(
                              balances: _effectiveNetBalances,
                              formatCurrency: _formatCurrency,
                            ),
                          if (_currentTab.isFinalized &&
                              _settlements.isNotEmpty)
                            TabSettlementsCard(
                              settlements: _settlements,
                              formatCurrency: _formatCurrency,
                              onTogglePaid: _toggleSettlementPaid,
                            )
                          else if (_calculatePersonTotals().isNotEmpty)
                            TabPersonTotalsCard(
                              personTotals: _calculatePersonTotals(),
                              formatCurrency: _formatCurrency,
                            ),
                          if (_tabBills.isNotEmpty) ..._buildBillCards(),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
      floatingActionButton: _currentTab.isFinalized ? null : _buildFAB(),
    );
  }

  Widget _buildEmptyState() {
    final colorScheme = Theme.of(context).colorScheme;
    final brightness = Theme.of(context).brightness;
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: colorScheme.primary.withValues(
                  alpha: brightness == Brightness.dark ? 0.15 : 0.08,
                ),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.receipt_long_outlined,
                size: 64,
                color: colorScheme.primary,
              ),
            ),
            const SizedBox(height: 28),
            Text(
              'No Bills Yet',
              style: textTheme.displaySmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: colorScheme.onSurface,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Scan a dinner receipt or log a shared trip expense — friends don\'t need an account.',
              textAlign: TextAlign.center,
              style: textTheme.bodyLarge?.copyWith(
                height: 1.5,
                color: colorScheme.onSurface.withValues(alpha: 0.7),
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _addReceiptToTab,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add First Expense'),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 14,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
            if (_currentTab.shareUrl != null) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _shareTab,
                icon: const Icon(Icons.person_add_alt_1_outlined),
                label: const Text('Invite People'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: colorScheme.primary,
                  side: BorderSide(color: colorScheme.primary),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ] else ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _isRetryingInvite ? null : _retryInviteSetup,
                icon: const Icon(Icons.link_outlined),
                label: Text(
                  _isRetryingInvite
                      ? 'Setting Up Invite Link…'
                      : 'Set Up Invite Link',
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: colorScheme.primary,
                  side: BorderSide(color: colorScheme.primary),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _buildBillCards() {
    final colorScheme = Theme.of(context).colorScheme;
    final brightness = Theme.of(context).brightness;

    return _tabBills.map((bill) {
      return Dismissible(
        key: Key('bill_${bill.id}'),
        direction:
            _currentTab.isFinalized
                ? DismissDirection.none
                : DismissDirection.endToStart,
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 24),
          margin: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.red.shade400, Colors.red.shade600],
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Icon(
            Icons.remove_circle_outline,
            color: Colors.white,
            size: 28,
          ),
        ),
        confirmDismiss: (_) async {
          HapticFeedback.mediumImpact();

          final confirmed = await showModalBottomSheet<bool>(
            context: context,
            backgroundColor: Colors.transparent,
            builder: (context) => TabRemoveBillSheet(billName: bill.billName),
          );

          return confirmed ?? false;
        },
        onDismissed: (_) => _removeBill(bill.id),
        child: Container(
          margin: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          decoration: BoxDecoration(
            color:
                brightness == Brightness.dark
                    ? colorScheme.surface
                    : Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color:
                    brightness == Brightness.dark
                        ? Colors.black.withValues(alpha: 0.2)
                        : Colors.black.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Semantics(
            label:
                '${bill.billName}, ${_formatCurrency(bill.total)}, ${bill.formattedDate}${!_currentTab.isFinalized ? '. Swipe left to remove' : ''}',
            button: true,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () async {
                  HapticFeedback.selectionClick();
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => BillDetailsScreen(bill: bill),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(20),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colorScheme.primaryContainer.withValues(
                            alpha: 0.6,
                          ),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          Icons.receipt_long,
                          color: colorScheme.primary,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              bill.billName,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: colorScheme.onSurface,
                                letterSpacing: -0.2,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              bill.formattedDate,
                              style: TextStyle(
                                color: colorScheme.onSurface.withValues(
                                  alpha: 0.6,
                                ),
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              (bill.paidByName != null &&
                                      bill.paidByName!.trim().isNotEmpty)
                                  ? 'Paid by ${bill.paidByName!.trim()} · ${bill.participantSummary}'
                                  : bill.participantSummary,
                              style: TextStyle(
                                color: colorScheme.onSurface.withValues(
                                  alpha: 0.5,
                                ),
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: colorScheme.primaryContainer.withValues(
                            alpha: 0.7,
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _formatCurrency(bill.usdTotal),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: colorScheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }).toList();
  }

  Widget _buildFAB() {
    final colorScheme = Theme.of(context).colorScheme;
    final brightness = Theme.of(context).brightness;

    return Container(
      height: 56,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: colorScheme.primary.withValues(
              alpha: brightness == Brightness.dark ? 0.2 : 0.3,
            ),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: FloatingActionButton.extended(
        onPressed: _addReceiptToTab,
        elevation: 0,
        backgroundColor: colorScheme.primary,
        foregroundColor: colorScheme.onPrimary,
        icon: const Icon(Icons.add, size: 22),
        label: const Text(
          'Add Receipt',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
          ),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
    );
  }
}
