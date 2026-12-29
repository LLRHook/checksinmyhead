import 'dart:async';

import 'package:checks_frontend/database/database.dart' hide Tab;
import 'package:checks_frontend/database/database_provider.dart';
import 'package:checks_frontend/models/tab.dart';
import 'package:checks_frontend/services/api_service.dart';
import 'package:checks_frontend/screens/settings/services/preferences_service.dart';
import 'package:drift/drift.dart';
import 'package:flutter/material.dart' hide Tab;

class TabManager extends ChangeNotifier {
  static final TabManager _instance = TabManager._internal();

  factory TabManager() => _instance;

  final _tabsStreamController = StreamController<List<AppTab>>.broadcast();

  Stream<List<AppTab>> get tabsStream => _tabsStreamController.stream;

  TabManager._internal();

  @override
  void dispose() {
    _tabsStreamController.close();
    super.dispose();
  }

  Future<List<AppTab>> getAllTabs() async {
    try {
      final tabsData = await DatabaseProvider.db.getAllTabs();
      final tabs = await Future.wait(tabsData.map(_tabDataToAppTab));
      if (!_tabsStreamController.isClosed) {
        _tabsStreamController.add(tabs);
      }
      return tabs;
    } catch (_) {
      debugPrint('Error fetching tabs');
      return [];
    }
  }

  Future<AppTab?> createTab(
    String name, {
    String description = '',
    String? creatorDisplayName,
    String displayCurrency = 'USD',
  }) async {
    final normalizedCurrency = displayCurrency.trim().toUpperCase().isEmpty
        ? 'USD'
        : displayCurrency.trim().toUpperCase();
    try {
      final id = await DatabaseProvider.db.insertTab(
        TabsCompanion(
          name: Value(name),
          description: Value(description),
          billIds: const Value(''),
          createdAt: Value(DateTime.now()),
        ),
      );
      await PreferencesService().setTabDisplayCurrency(id, normalizedCurrency);

      await _syncTabToBackend(
        id,
        name,
        description,
        creatorDisplayName: creatorDisplayName,
        displayCurrency: normalizedCurrency,
      );

      final tabData = await DatabaseProvider.db.getTabById(id);
      if (tabData == null) return null;

      final tab = await _tabDataToAppTab(tabData);
      notifyListeners();
      return tab;
    } catch (_) {
      debugPrint('Error creating tab');
      return null;
    }
  }

  Future<void> deleteTab(int id) async {
    try {
      await DatabaseProvider.db.deleteTab(id);
      await getAllTabs();
      notifyListeners();
    } catch (_) {
      debugPrint('Error deleting tab');
    }
  }

  Future<bool> addBillsToTab(int tabId, List<int> billIds) async {
    try {
      final tabData = await DatabaseProvider.db.getTabById(tabId);
      if (tabData == null) return false;

      final existingIds = AppTab.parseBillIds(tabData.billIds);
      final attachedIds = <int>[];

      if (tabData.accessToken != null && tabData.backendId != null) {
        final apiService = ApiService();

        var syncSucceeded = true;
        for (final localBillId in billIds) {
          if (existingIds.contains(localBillId)) continue;
          final billData = await DatabaseProvider.db.getBillById(localBillId);
          final shareUrl = billData?.shareUrl;
          final backendBill = _parseBillShareUrl(shareUrl);
          if (backendBill == null) {
            debugPrint('Skipping backend tab sync for bill without share URL');
            syncSucceeded = false;
            continue;
          }

          try {
            await apiService.addBillToTab(
              tabData.backendId!,
              backendBill.id,
              tabData.accessToken!,
              billToken: backendBill.token,
              memberToken: tabData.memberToken,
            );
            attachedIds.add(localBillId);
          } on ApiException {
            syncSucceeded = false;
          }
        }
        await DatabaseProvider.db.updateTab(
          tabId,
          TabsCompanion(
            billIds: Value([...existingIds, ...attachedIds].join(',')),
          ),
        );
        notifyListeners();
        return syncSucceeded;
      }

      attachedIds.addAll(billIds.where((id) => !existingIds.contains(id)));
      await DatabaseProvider.db.updateTab(
        tabId,
        TabsCompanion(
          billIds: Value([...existingIds, ...attachedIds].join(',')),
        ),
      );

      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Error adding bills to tab');
      return false;
    }
  }

  Future<void> _syncTabToBackend(
    int localId,
    String name,
    String description, {
    String? creatorDisplayName,
    String displayCurrency = 'USD',
  }) async {
    try {
      final apiService = ApiService();
      final response = await apiService.createTab(
        name,
        description,
        creatorDisplayName: creatorDisplayName,
        displayCurrency: displayCurrency,
      );

      final companion = TabsCompanion(
        backendId: Value(response.tabId),
        accessToken: Value(response.accessToken),
        shareUrl: Value(response.shareUrl),
        memberToken: Value(response.memberToken),
        role: Value(response.memberToken != null ? 'creator' : null),
      );
      await DatabaseProvider.db.updateTab(localId, companion);
      notifyListeners();
    } catch (_) {
      debugPrint('Error syncing tab to backend');
    }
  }

  Future<void> removeBillFromTab(int tabId, int billId) async {
    try {
      final tabData = await DatabaseProvider.db.getTabById(tabId);
      if (tabData == null) return;

      final billData = await DatabaseProvider.db.getBillById(billId);
      final remoteBillId = _parseRemoteBillId(billData?.shareUrl);
      if (remoteBillId != null &&
          tabData.backendId != null &&
          tabData.accessToken != null) {
        try {
          await ApiService().removeBillFromTab(
            tabData.backendId!,
            remoteBillId,
            tabData.accessToken!,
            memberToken: tabData.memberToken,
          );
        } on ApiException {
          // Keep local removal even if backend is temporarily unreachable.
        }
      }

      final existingIds = AppTab.parseBillIds(tabData.billIds);
      existingIds.remove(billId);

      await DatabaseProvider.db.updateTab(
        tabId,
        TabsCompanion(billIds: Value(existingIds.join(','))),
      );

      notifyListeners();
    } catch (e) {
      debugPrint('Error removing bill from tab');
    }
  }

  int? _parseRemoteBillId(String? shareUrl) {
    if (shareUrl == null || shareUrl.isEmpty) return null;
    final parsed = _parseBillShareUrl(shareUrl);
    if (parsed != null) return parsed.id;
    final uri = Uri.tryParse(shareUrl);
    if (uri != null &&
        uri.scheme == 'billington' &&
        uri.host == 'tab' &&
        uri.pathSegments.length >= 3 &&
        uri.pathSegments[1] == 'bill') {
      return int.tryParse(uri.pathSegments[2]);
    }
    return null;
  }

  Future<AppTab?> getTabById(int id) async {
    try {
      final tabData = await DatabaseProvider.db.getTabById(id);
      if (tabData == null) return null;
      return _tabDataToAppTab(tabData);
    } catch (e) {
      debugPrint('Error fetching tab');
      return null;
    }
  }

  /// Opens a shared trip link directly without requiring upfront roster signup.
  Future<AppTab?> openTripLink(String shareUrl) async {
    try {
      final uri = Uri.parse(shareUrl.trim());
      const allowedHosts = {'billingtonapp.vercel.app', 'billington.app'};
      if (uri.scheme != 'https' || !allowedHosts.contains(uri.host)) {
        return null;
      }

      final pathSegments = uri.pathSegments;
      if (pathSegments.length < 2 || pathSegments[0] != 't') return null;

      final tabId = int.tryParse(pathSegments[1]);
      final accessToken = uri.queryParameters['t'];
      if (tabId == null || accessToken == null || accessToken.isEmpty) {
        return null;
      }

      final existing = (await DatabaseProvider.db.getAllTabs()).where(
        (tab) => tab.backendId == tabId && tab.accessToken == accessToken,
      );
      if (existing.isNotEmpty) {
        return _tabDataToAppTab(existing.first);
      }

      final tabData = await ApiService().getTabData(tabId, accessToken);
      final localId = await DatabaseProvider.db.insertTab(
        TabsCompanion(
          name: Value(tabData['name'] ?? 'Shared Trip'),
          description: Value(tabData['description'] ?? ''),
          billIds: const Value(''),
          backendId: Value(tabId),
          accessToken: Value(accessToken),
          shareUrl: Value(shareUrl.trim()),
          isRemote: const Value(true),
          createdAt: Value(DateTime.now()),
        ),
      );

      final insertedTab = await DatabaseProvider.db.getTabById(localId);
      if (insertedTab == null) return null;

      final displayCurrency =
          (tabData['display_currency'] as String? ?? 'USD').toUpperCase();
      await PreferencesService().setTabDisplayCurrency(
        localId,
        displayCurrency,
      );

      final tab = await _tabDataToAppTab(insertedTab);
      notifyListeners();
      return tab;
    } on ApiException {
      rethrow;
    } catch (_) {
      return null;
    }
  }

  // Use the Drift-generated Tab type (not Flutter's Tab widget)
  Future<AppTab> _tabDataToAppTab(dynamic tabData) async {
    final appTab = AppTab(
      id: tabData.id,
      name: tabData.name,
      description: tabData.description,
      createdAt: tabData.createdAt,
      billIds: AppTab.parseBillIds(tabData.billIds),
      backendId: tabData.backendId,
      accessToken: tabData.accessToken,
      shareUrl: tabData.shareUrl,
      finalized: tabData.finalized,
      memberToken: tabData.memberToken,
      role: tabData.role,
      isRemote: tabData.isRemote,
      displayCurrency: 'USD',
    );
    if (appTab.id == null) return appTab;
    final currency = await PreferencesService().getTabDisplayCurrency(
      appTab.id!,
    );
    return appTab.copyWith(displayCurrency: currency);
  }

  _BackendBillRef? _parseBillShareUrl(String? shareUrl) {
    if (shareUrl == null || shareUrl.isEmpty) return null;

    final uri = Uri.tryParse(shareUrl);
    if (uri == null || uri.pathSegments.length < 2) return null;
    if (uri.pathSegments[uri.pathSegments.length - 2] != 'b') return null;

    final billId = int.tryParse(uri.pathSegments.last);
    final token = uri.queryParameters['t'];
    if (billId == null || token == null || token.isEmpty) return null;

    return _BackendBillRef(billId, token);
  }
}

class _BackendBillRef {
  final int id;
  final String token;

  const _BackendBillRef(this.id, this.token);
}
