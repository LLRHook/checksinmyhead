import 'package:checks_frontend/screens/quick_split/bill_entry/utils/currency_formatter.dart';
import 'package:checks_frontend/services/api_service.dart';
import 'package:checks_frontend/screens/lazy_bill_claim_state.dart';
import 'package:checks_frontend/screens/settings/services/preferences_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

class LazyBillClaimScreen extends StatefulWidget {
  const LazyBillClaimScreen({
    super.key,
    required this.billId,
    required this.token,
    this.apiService,
  });

  final String billId;
  final String token;
  final ApiService? apiService;

  @override
  State<LazyBillClaimScreen> createState() => _LazyBillClaimScreenState();
}

class _LazyBillClaimScreenState extends State<LazyBillClaimScreen> {
  late final ApiService _api = widget.apiService ?? ApiService();
  Map<String, dynamic>? _bill;
  String _name = '';
  bool _loading = true;
  bool _saving = false;
  bool _paying = false;
  int? _togglingShareId;
  String? _error;
  bool _showPayment = false;
  Map<int, List<Map<String, dynamic>>>? _draftAssignments;

  String get _nameKey => 'lazy_bill_name_${widget.billId}';

  bool get _isLazyMode => _bill?['lazy_mode'] == true;

  @override
  void initState() {
    super.initState();
    _loadBill();
  }

  Future<void> _loadBill() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final bill = await _api.getSharedBill(widget.billId, widget.token);
      final profileName = await PreferencesService().getDisplayName();
      if (!mounted) return;
      setState(() {
        _bill = bill;
        _name = prefs.getString(_nameKey) ?? profileName ?? '';
        _draftAssignments = null;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error =
            error is ApiException ? error.message : 'Could not load this bill.';
      });
    }
  }

  List<Map<String, dynamic>> get _items =>
      ((_bill?['items'] as List<dynamic>?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();

  List<Map<String, dynamic>> get _shares =>
      ((_bill?['person_shares'] as List<dynamic>?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();

  List<Map<String, dynamic>> _assignmentsFor(Map<String, dynamic> item) =>
      _draftAssignments?[item['id'] as int] ?? _originalAssignments(item);

  List<Map<String, dynamic>> _originalAssignments(Map<String, dynamic> item) =>
      ((item['assignments'] as List<dynamic>?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();

  bool get _selectionChanged {
    return _items.any(
      (item) =>
          !lazyAssignmentsEqual(
            _assignmentsFor(item),
            _originalAssignments(item),
          ),
    );
  }

  Map<String, dynamic>? get _myShare {
    for (final share in _shares) {
      if ((share['person_name'] as String? ?? '').toLowerCase() ==
          _name.toLowerCase()) {
        return share;
      }
    }
    return null;
  }

  String get _currency => _bill?['currency_code'] as String? ?? 'USD';

  Future<void> _chooseName() async {
    final controller = TextEditingController(text: _name);
    final name = await showDialog<String>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('What should we call you?'),
            content: TextField(
              controller: controller,
              autofocus: true,
              maxLength: 30,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(hintText: 'Your name'),
              onSubmitted: (value) => Navigator.pop(context, value.trim()),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, controller.text.trim()),
                child: const Text('Continue'),
              ),
            ],
          ),
    );
    if (name == null || name.trim().isEmpty || name.trim().length > 30) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_nameKey, name.trim());
    if (!mounted) return;
    setState(() {
      _name = name.trim();
      _draftAssignments = null;
    });
  }

  Future<void> _toggleItem(Map<String, dynamic> item) async {
    if (!canChangeLazyBillSelection(
      saving: _saving,
      paid: _myShare?['paid'] == true,
    )) {
      return;
    }
    if (_name.isEmpty) {
      await _chooseName();
      if (_name.isEmpty) return;
    }
    final assignments = _assignmentsFor(item);
    final assignedToMe = assignments.any(
      (assignment) =>
          (assignment['person_name'] as String? ?? '').toLowerCase() ==
          _name.toLowerCase(),
    );
    final nextAssignments =
        assignedToMe
            ? removeLazyAssignmentLeavingRemainder(assignments, _name)
            : setLazyAssignmentPercentage(
              assignments,
              _name,
              remainingLazyPercentage(assignments),
            );
    setState(() {
      _setDraftAssignments(item['id'] as int, nextAssignments);
      _error = null;
    });
  }

  void _setDraftAssignments(
    int itemId,
    List<Map<String, dynamic>> assignments,
  ) {
    _draftAssignments = {...?_draftAssignments, itemId: assignments};
  }

  Future<void> _editSplit(Map<String, dynamic> item) async {
    if (_saving || _myShare?['paid'] == true) return;
    if (_name.isEmpty) {
      await _chooseName();
      if (_name.isEmpty || !mounted) return;
    }
    final assignments = _assignmentsFor(item);
    Map<String, dynamic>? myAssignment;
    for (final assignment in assignments) {
      if ((assignment['person_name'] as String? ?? '').toLowerCase() ==
          _name.toLowerCase()) {
        myAssignment = assignment;
        break;
      }
    }
    final available = remainingLazyPercentage(
      assignments,
      excludingPerson: _name,
    );
    if (available < 1 && myAssignment == null) return;
    final maximum = available.floor().clamp(1, 100);
    var percentage =
        myAssignment == null
            ? maximum
            : (myAssignment['percentage'] as num).round().clamp(1, maximum);
    final result = await showDialog<int>(
      context: context,
      builder:
          (context) => StatefulBuilder(
            builder:
                (context, setDialogState) => AlertDialog(
                  title: Text('Split ${item['name'] as String? ?? 'item'}'),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Choose how much you had. The rest stays available for someone else to claim.',
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('You · $percentage%'),
                          Text(
                            '${(available - percentage).round()}% unclaimed',
                          ),
                        ],
                      ),
                      Slider(
                        value: percentage.toDouble(),
                        min: 1,
                        max: maximum.toDouble(),
                        divisions: maximum > 1 ? maximum - 1 : null,
                        label: '$percentage%',
                        onChanged:
                            (value) => setDialogState(
                              () => percentage = value.round(),
                            ),
                      ),
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(context, percentage),
                      child: const Text('Apply split'),
                    ),
                  ],
                ),
          ),
    );
    if (result == null || !mounted) return;
    setState(() {
      _setDraftAssignments(
        item['id'] as int,
        setLazyAssignmentPercentage(assignments, _name, result.toDouble()),
      );
      _error = null;
    });
  }

  Future<void> _reviewSelection() async {
    if (_saving || _myShare?['paid'] == true) return;
    final updates = <Map<String, dynamic>>[];
    for (final item in _items) {
      final assignments = _assignmentsFor(item);
      if (lazyAssignmentsEqual(assignments, _originalAssignments(item))) {
        continue;
      }
      updates.add({
        'item_id': item['id'],
        'expected_updated_at': item['updated_at'],
        'assignments': assignments,
      });
    }
    if (updates.isEmpty) {
      setState(() => _showPayment = true);
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final updatedBill = await _api.updateLazyBillItemAssignments(
        billId: widget.billId,
        token: widget.token,
        updates: updates,
      );
      if (!mounted) return;
      setState(() {
        _bill = updatedBill;
        _draftAssignments = null;
        _showPayment = true;
      });
    } catch (error) {
      await _loadBill();
      if (mounted) {
        setState(
          () =>
              _error =
                  error is ApiException
                      ? error.message
                      : 'Could not save your selection. Refresh and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _markPaid() async {
    final share = _myShare;
    if (share == null) return;
    setState(() => _paying = true);
    try {
      await _api.updateSharedBillPaid(
        billId: widget.billId,
        shareId: share['id'] as int,
        token: widget.token,
        paid: true,
      );
      if (mounted && _bill != null) {
        final updatedShares =
            _shares
                .map(
                  (candidate) =>
                      candidate['id'] == share['id']
                          ? {...candidate, 'paid': true}
                          : candidate,
                )
                .toList();
        setState(() {
          _bill = {..._bill!, 'person_shares': updatedShares};
          _showPayment = false;
        });
      }
      if (mounted) {
        Navigator.of(
          context,
          rootNavigator: true,
        ).pushNamedAndRemoveUntil('/landing', (route) => false);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not save payment status. Try again.');
      }
    } finally {
      if (mounted) setState(() => _paying = false);
    }
  }

  List<Map<String, dynamic>> get _paymentMethods =>
      ((_bill?['payment_methods'] as List<dynamic>?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();

  Map<String, dynamic>? get _venmoMethod {
    for (final method in _paymentMethods) {
      if ((method['name'] as String? ?? '').toLowerCase().contains('venmo')) {
        return method;
      }
    }
    return null;
  }

  String _formatMoney(double amount) =>
      CurrencyFormatter.formatCurrency(amount, currencyCode: _currency);

  void _copyPaymentHandle(String label, String identifier) {
    Clipboard.setData(ClipboardData(text: identifier));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Copied $label: $identifier'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _toggleSharePaid(Map<String, dynamic> share) async {
    final shareId = share['id'] as int?;
    if (shareId == null || _togglingShareId != null) return;
    final nextPaid = share['paid'] != true;
    setState(() {
      _togglingShareId = shareId;
      _error = null;
    });
    try {
      await _api.updateSharedBillPaid(
        billId: widget.billId,
        shareId: shareId,
        token: widget.token,
        paid: nextPaid,
      );
      if (!mounted || _bill == null) return;
      final updatedShares =
          _shares
              .map(
                (candidate) =>
                    candidate['id'] == shareId
                        ? {...candidate, 'paid': nextPaid}
                        : candidate,
              )
              .toList();
      setState(() {
        _bill = {..._bill!, 'person_shares': updatedShares};
      });
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not update payment status. Try again.');
      }
    } finally {
      if (mounted) setState(() => _togglingShareId = null);
    }
  }

  Future<void> _payWithVenmo(double amount) async {
    final venmo = _venmoMethod;
    if (venmo == null) return;
    final handle = (venmo['identifier'] as String? ?? '').trim();
    if (handle.isEmpty) return;

    double usdAmount = amount;
    var note = _bill?['name'] as String? ?? 'Billington bill';
    if (_currency != 'USD') {
      final usdRate = (_bill?['usd_exchange_rate'] as num?)?.toDouble();
      if (usdRate == null || usdRate <= 0) {
        _copyPaymentHandle('Venmo', handle);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Venmo only accepts USD. Copied $handle so you can convert ${_formatMoney(amount)}.',
              ),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
        return;
      }
      usdAmount = ((amount * usdRate) * 100).round() / 100;
      note = '$note (${_formatMoney(amount)})';
    }

    final queryParameters = {
      'txn': 'pay',
      'recipients': handle.replaceFirst('@', ''),
      'amount': usdAmount.toStringAsFixed(2),
      'note': note,
    };
    final appUri = Uri(
      scheme: 'venmo',
      host: 'paycharge',
      queryParameters: queryParameters,
    );
    final webUri = Uri.https('account.venmo.com', '/pay', {
      'recipients': handle.replaceFirst('@', ''),
      'amount': usdAmount.toStringAsFixed(2),
      'note': note,
    });

    try {
      if (await canLaunchUrl(appUri)) {
        final launched = await launchUrl(
          appUri,
          mode: LaunchMode.externalApplication,
        );
        if (launched) return;
      }
    } catch (_) {
      // Fall through to web checkout link.
    }

    try {
      final launchedWeb = await launchUrl(
        webUri,
        mode: LaunchMode.externalApplication,
      );
      if (launchedWeb) return;
    } catch (_) {
      // Fall through to clipboard fallback.
    }

    if (mounted) {
      _copyPaymentHandle('Venmo', handle);
    }
  }

  Widget _buildPaymentMethodsCard(ThemeData theme) {
    final methods =
        _paymentMethods
            .where(
              (method) =>
                  ((method['identifier'] as String?) ?? '').trim().isNotEmpty,
            )
            .toList();
    if (methods.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        Text(
          'How to pay',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (final method in methods)
                ListTile(
                  title: Text(method['name'] as String? ?? 'Payment'),
                  subtitle: Text((method['identifier'] as String).trim()),
                  trailing: IconButton(
                    tooltip: 'Copy ${method['name'] ?? 'payment'} handle',
                    icon: const Icon(Icons.content_copy_outlined),
                    onPressed:
                        () => _copyPaymentHandle(
                          method['name'] as String? ?? 'Payment',
                          (method['identifier'] as String).trim(),
                        ),
                  ),
                  onTap:
                      () => _copyPaymentHandle(
                        method['name'] as String? ?? 'Payment',
                        (method['identifier'] as String).trim(),
                      ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _deleteSharedBill() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: const Text('Delete shared link?'),
            content: const Text(
              'This permanently deletes this bill from the server and invalidates the link for everyone.',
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
                child: const Text('Delete link'),
              ),
            ],
          ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _api.deleteSharedBill(
        billId: widget.billId,
        token: widget.token,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(
        () =>
            _error =
                error is ApiException
                    ? error.message
                    : 'Could not delete shared link.',
      );
    }
  }

  Widget _buildSharedBillBody(ThemeData theme, Map<String, dynamic> bill) {
    final billTotal = (bill['total'] as num?)?.toDouble() ?? 0;
    final subtotal = (bill['subtotal'] as num?)?.toDouble() ?? 0;
    final tax = (bill['tax'] as num?)?.toDouble() ?? 0;
    final tip = (bill['tip_amount'] as num?)?.toDouble() ?? 0;
    final hasVenmo = _venmoMethod != null;
    final paidCount = _shares.where((share) => share['paid'] == true).length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        Text(
          'Total',
          style: theme.textTheme.titleMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          _formatMoney(billTotal),
          style: theme.textTheme.displaySmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        if (_shares.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            '$paidCount of ${_shares.length} paid',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        const SizedBox(height: 16),
        Card(
          child: Column(
            children: [
              ListTile(
                title: const Text('Subtotal'),
                trailing: Text(_formatMoney(subtotal)),
              ),
              ListTile(
                title: const Text('Tax'),
                trailing: Text(_formatMoney(tax)),
              ),
              ListTile(
                title: const Text('Tip'),
                trailing: Text(_formatMoney(tip)),
              ),
            ],
          ),
        ),
        if (_shares.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text(
            'Shares',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final share in _shares)
                  Builder(
                    builder: (context) {
                      final shareId = share['id'] as int?;
                      final personName =
                          share['person_name'] as String? ?? 'Friend';
                      final shareTotal =
                          (share['total'] as num?)?.toDouble() ?? 0;
                      final isPaid = share['paid'] == true;
                      final isUpdating =
                          shareId != null && _togglingShareId == shareId;
                      final claimedItems = _items
                          .where(
                            (item) => _originalAssignments(item).any(
                              (assignment) =>
                                  (assignment['person_name'] as String? ?? '')
                                      .toLowerCase() ==
                                  personName.toLowerCase(),
                            ),
                          )
                          .map((item) => item['name'] as String? ?? 'Item')
                          .toList();
                      return ListTile(
                        title: Text(personName),
                        subtitle: Text(
                          claimedItems.isEmpty
                              ? _formatMoney(shareTotal)
                              : '${_formatMoney(shareTotal)} · ${claimedItems.join(', ')}',
                        ),
                        trailing: Wrap(
                          spacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (hasVenmo && !isPaid && shareTotal > 0)
                              IconButton(
                                tooltip: 'Pay $personName\'s share with Venmo',
                                icon: const Icon(Icons.open_in_new),
                                onPressed: () => _payWithVenmo(shareTotal),
                              ),
                            isPaid
                                ? ActionChip(
                                  avatar: const Icon(
                                    Icons.check_circle,
                                    size: 16,
                                  ),
                                  label: const Text('Paid'),
                                  onPressed:
                                      isUpdating
                                          ? null
                                          : () => _toggleSharePaid(share),
                                )
                                : OutlinedButton(
                                  onPressed:
                                      isUpdating
                                          ? null
                                          : () => _toggleSharePaid(share),
                                  child: Text(
                                    isUpdating ? 'Saving…' : 'Mark paid',
                                  ),
                                ),
                          ],
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        ],
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              _error!,
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
        _buildPaymentMethodsCard(theme),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_error != null && _bill == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Shared bill')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(_error!, textAlign: TextAlign.center),
          ),
        ),
      );
    }
    final bill = _bill!;
    if (!_isLazyMode) {
      return Scaffold(
        appBar: AppBar(
          title: Text(bill['name'] as String? ?? 'Shared bill'),
          actions: [
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'delete') _deleteSharedBill();
              },
              itemBuilder:
                  (_) => const [
                    PopupMenuItem(
                      value: 'delete',
                      child: Text('Delete shared link'),
                    ),
                  ],
            ),
          ],
        ),
        body: _buildSharedBillBody(theme, bill),
      );
    }

    final total = (_myShare?['total'] as num?)?.toDouble() ?? 0;
    final isPaid = _myShare?['paid'] == true;
    final venmoExists = _venmoMethod != null;
    final showReviewButton =
        (_selectionChanged || (_myShare != null && total > 0)) && !isPaid;

    return Scaffold(
      appBar: AppBar(
        title: Text(bill['name'] as String? ?? 'Choose your items'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'delete') _deleteSharedBill();
            },
            itemBuilder:
                (_) => const [
                  PopupMenuItem(
                    value: 'delete',
                    child: Text('Delete shared link'),
                  ),
                ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: [
          if (!_showPayment) ...[
            Text(
              'Choose what you had',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            if (isPaid)
              Text(
                'Your share is marked paid. Your items are locked.',
                style: theme.textTheme.bodyMedium,
              )
            else if (_name.isEmpty)
              Text(
                'Tap an item to get started.',
                style: theme.textTheme.bodyMedium,
              )
            else
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Picking as $_name',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                  TextButton(
                    onPressed: _saving ? null : _chooseName,
                    child: const Text('Change'),
                  ),
                ],
              ),
            const SizedBox(height: 18),
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (final item in _items)
                    Builder(
                      builder: (context) {
                        final assignments = _assignmentsFor(item);
                        final mine = assignments.any(
                          (assignment) =>
                              (assignment['person_name'] as String? ?? '')
                                  .toLowerCase() ==
                              _name.toLowerCase(),
                        );
                        final myAssignment = assignments.where(
                          (assignment) =>
                              (assignment['person_name'] as String? ?? '')
                                  .toLowerCase() ==
                              _name.toLowerCase(),
                        );
                        final myPercentage =
                            myAssignment.isEmpty
                                ? 0.0
                                : (myAssignment.first['percentage'] as num)
                                    .toDouble();
                        final paid = isLazyItemFullyPaid(assignments, _shares);
                        final locked = isPaid || paid;
                        final available = remainingLazyPercentage(assignments);
                        final unavailable = !mine && available < 1;
                        final canChange = canChangeLazyBillSelection(
                          saving: _saving,
                          paid: locked,
                        );
                        return ListTile(
                          enabled: canChange && !unavailable,
                          onTap: () => _toggleItem(item),
                          leading: Checkbox(
                            value: mine,
                            onChanged:
                                !canChange || unavailable
                                    ? null
                                    : (_) => _toggleItem(item),
                          ),
                          title: Text(item['name'] as String? ?? 'Item'),
                          subtitle: Text(
                            locked
                                ? isPaid
                                    ? 'Paid'
                                    : 'Part of this item paid'
                                : unavailable
                                ? 'Taken by ${assignments.first['person_name']}'
                                : mine && myPercentage < 100
                                ? '${myPercentage.round()}% · ${CurrencyFormatter.formatCurrency((((item['price'] as num?)?.toDouble() ?? 0) * myPercentage / 100), currencyCode: _currency)}'
                                : assignments.isNotEmpty && available < 100
                                ? '${available.floor()}% unclaimed'
                                : CurrencyFormatter.formatCurrency(
                                  (item['price'] as num?)?.toDouble() ?? 0,
                                  currencyCode: _currency,
                                ),
                          ),
                          trailing: IconButton(
                            tooltip: 'Edit split for ${item['name']}',
                            onPressed:
                                !canChange || unavailable
                                    ? null
                                    : () => _editSplit(item),
                            icon: const Icon(Icons.people_alt_outlined),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  _error!,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            if (showReviewButton) ...[
              const SizedBox(height: 18),
              FilledButton(
                onPressed: _saving ? null : _reviewSelection,
                child: Text(
                  _saving
                      ? 'Saving selection…'
                      : _selectionChanged
                      ? 'Save & view total'
                      : 'View total & pay (${_formatMoney(total)})',
                ),
              ),
            ],
          ] else ...[
            Text('Your total', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              _formatMoney(total),
              style: theme.textTheme.displaySmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Column(
                children: [
                  ListTile(
                    title: const Text('Your items'),
                    trailing: Text(
                      _formatMoney(
                        (_myShare?['subtotal'] as num?)?.toDouble() ?? 0,
                      ),
                    ),
                  ),
                  ListTile(
                    title: const Text('Tax'),
                    trailing: Text(
                      _formatMoney(
                        (_myShare?['tax_share'] as num?)?.toDouble() ?? 0,
                      ),
                    ),
                  ),
                  ListTile(
                    title: const Text('Tip'),
                    trailing: Text(
                      _formatMoney(
                        (_myShare?['tip_share'] as num?)?.toDouble() ?? 0,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (venmoExists) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => _payWithVenmo(total),
                icon: const Icon(Icons.open_in_new),
                label: const Text('Pay with Venmo'),
              ),
            ],
            _buildPaymentMethodsCard(theme),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _paying ? null : _markPaid,
              child: Text(_paying ? 'Saving…' : 'Mark as paid'),
            ),
            TextButton(
              onPressed: () => setState(() => _showPayment = false),
              child: const Text('Back to items'),
            ),
          ],
        ],
      ),
    );
  }
}
