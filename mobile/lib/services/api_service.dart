// lib/services/api_service.dart

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:checks_frontend/services/api_config.dart';
import 'package:checks_frontend/models/bill_item.dart';
import 'package:checks_frontend/models/person.dart';
import 'package:checks_frontend/models/exchange_rate_quote.dart';

/// Exception thrown when an API request fails.
class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final bool isTimeout;
  final bool isNetworkError;

  ApiException(
    this.message, {
    this.statusCode,
    this.isTimeout = false,
    this.isNetworkError = false,
  });

  @override
  String toString() => message;
}

class ApiService {
  static const _timeout = Duration(seconds: 30);

  String get baseUrl => ApiConfig.baseUrl;

  Future<T> _withStandardErrors<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw ApiException(
        'Request timed out. Check your connection.',
        isTimeout: true,
      );
    } on SocketException {
      throw ApiException('Could not connect to server.', isNetworkError: true);
    } catch (_) {
      throw ApiException('An unexpected error occurred.');
    }
  }

  Future<Map<String, dynamic>> getSharedBill(
    String billId,
    String token,
  ) async {
    final response = await http
        .get(
          Uri.parse('$baseUrl/api/bills/$billId'),
          headers: {'Authorization': 'Bearer $token'},
        )
        .timeout(_timeout);
    if (response.statusCode != 200) {
      throw ApiException(
        'Could not load this bill',
        statusCode: response.statusCode,
      );
    }
    final data = jsonDecode(response.body);
    if (data is! Map<String, dynamic>) {
      throw ApiException('Invalid bill response');
    }
    return data;
  }

  Future<Map<String, dynamic>> updateLazyBillItemAssignments({
    required String billId,
    required String token,
    required List<Map<String, dynamic>> updates,
  }) async {
    final response = await http
        .patch(
          Uri.parse('$baseUrl/api/bills/$billId/assignments'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode({'updates': updates}),
        )
        .timeout(_timeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(
        response.statusCode == 409
            ? 'Someone changed the item selection. Refresh and try again.'
            : 'Could not save item selection',
        statusCode: response.statusCode,
      );
    }
    final data = jsonDecode(response.body);
    if (data is! Map<String, dynamic>) {
      throw ApiException('Invalid bill response');
    }
    return data;
  }

  Future<void> updateSharedBillPaid({
    required String billId,
    required int shareId,
    required String token,
    required bool paid,
  }) async {
    final response = await http
        .patch(
          Uri.parse('$baseUrl/api/bills/$billId/shares/$shareId'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode({'paid': paid}),
        )
        .timeout(_timeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException('Could not update payment status');
    }
  }

  Future<double> getCurrencyRate(String from, String to) async {
    final normalizedFrom = from.toUpperCase();
    final normalizedTo = to.toUpperCase();
    if (normalizedFrom == normalizedTo) return 1.0;

    final uri = Uri.parse(
      '$baseUrl/api/currency/rate?from=$normalizedFrom&to=$normalizedTo',
    );
    try {
      final response = await http.get(uri).timeout(_timeout);
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final rate = (data['rate'] as num? ?? data['value'] as num?)?.toDouble();
        if (rate != null && rate > 0) {
          return rate;
        }
      }
    } catch (_) {
      // Fall through to daily USD quote fallback below.
    }

    if (normalizedFrom == 'USD') {
      final quote = await getExchangeRate(normalizedTo);
      if (quote.usdRate > 0) {
        return 1.0 / quote.usdRate;
      }
    }

    throw ApiException('Exchange rate unavailable');
  }

  /// Uploads a completed bill to the backend
  Future<BillUploadResponse> uploadBill({
    required String billName,
    required List<Person> participants,
    required Map<Person, double> personShares,
    required List<BillItem> items,
    required double subtotal,
    required double tax,
    bool taxIncluded = false,
    double serviceCharge = 0.0,
    required double tipAmount,
    required double tipPercentage,
    required double total,
    required List<Map<String, String>> paymentMethods,
    String currencyCode = 'USD',
    String? displayCurrency,
    bool lazyMode = false,
    Set<String> paidPersonNames = const {},
    String? paidByName,
  }) async {
    return _withStandardErrors(() async {
      final requestBody = buildBillRequest(
        billName: billName,
        participants: participants,
        personShares: personShares,
        items: items,
        subtotal: subtotal,
        tax: tax,
        taxIncluded: taxIncluded,
        serviceCharge: serviceCharge,
        tipAmount: tipAmount,
        tipPercentage: tipPercentage,
        total: total,
        paymentMethods: paymentMethods,
        currencyCode: currencyCode,
        displayCurrency: displayCurrency,
        lazyMode: lazyMode,
        paidPersonNames: paidPersonNames,
        paidByName: paidByName,
      );

      final response = await http
          .post(
            Uri.parse('$baseUrl/api/bills'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(requestBody),
          )
          .timeout(_timeout);

      if (response.statusCode == 201) {
        final data = jsonDecode(response.body) as Map<String, dynamic>?;
        if (data == null) {
          throw ApiException('Failed to parse bill upload response');
        }
        final result = BillUploadResponse.fromJson(data);
        if (!result.isAuthoritativeFor(currencyCode)) {
          throw ApiException(
            'The server did not confirm this daily conversion. Nothing was saved; retry or use USD.',
          );
        }
        return result;
      } else {
        throw ApiException(
          'Failed to upload bill',
          statusCode: response.statusCode,
        );
      }
    });
  }

  Future<ExchangeRateQuote> getExchangeRate(String currencyCode) async {
    final normalized = currencyCode.toUpperCase();
    if (normalized == 'USD') return const ExchangeRateQuote.usd();
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/api/exchange-rates/$normalized'))
          .timeout(_timeout);
      if (response.statusCode != 200) {
        throw ApiException(
          'Daily exchange rate unavailable. Retry or use USD.',
          statusCode: response.statusCode,
        );
      }
      final data = jsonDecode(response.body) as Map<String, dynamic>?;
      if (data == null) throw ApiException('Invalid exchange rate response.');
      final quote = ExchangeRateQuote.fromJson(data);
      if (!quote.isValid || quote.currencyCode != normalized) {
        throw ApiException('Invalid exchange rate response.');
      }
      return quote;
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw ApiException(
        'Daily exchange rate timed out. Retry or use USD.',
        isTimeout: true,
      );
    } on SocketException {
      throw ApiException(
        'Could not load the daily rate. Retry or use USD.',
        isNetworkError: true,
      );
    } catch (_) {
      throw ApiException('Invalid exchange rate response.');
    }
  }

  Map<String, dynamic> buildBillRequest({
    required String billName,
    required List<Person> participants,
    required Map<Person, double> personShares,
    required List<BillItem> items,
    required double subtotal,
    required double tax,
    bool taxIncluded = false,
    double serviceCharge = 0.0,
    required double tipAmount,
    required double tipPercentage,
    required double total,
    required List<Map<String, String>> paymentMethods,
    required String currencyCode,
    String? displayCurrency,
    bool lazyMode = false,
    Set<String> paidPersonNames = const {},
    String? paidByName,
  }) {
    final trimmedPayer = paidByName?.trim() ?? '';
    return {
      'name': billName,
      'subtotal': _roundCents(subtotal),
      'tax': _roundCents(tax),
      if (taxIncluded) 'tax_included': true,
      if (serviceCharge > 0) 'service_charge': _roundCents(serviceCharge),
      'tip_amount': _roundCents(tipAmount),
      'tip_percentage': tipPercentage,
      'total': _roundCents(total),
      'currency_code': currencyCode,
      'display_currency': displayCurrency ?? currencyCode,
      'lazy_mode': lazyMode,
      if (trimmedPayer.isNotEmpty) 'paid_by_name': trimmedPayer,
      'participants': participants.map((p) => {'name': p.name}).toList(),
      'items': _buildItemsJson(items),
      'person_shares': _buildPersonSharesJson(
        personShares,
        items,
        subtotal,
        tax,
        tipAmount,
        total,
        paidPersonNames: paidPersonNames,
      ),
      'payment_methods': paymentMethods,
    };
  }

  static double _roundCents(double value) => (value * 100).roundToDouble() / 100;

  List<Map<String, dynamic>> _buildItemsJson(List<BillItem> items) {
    return items.map((item) {
      // Map person assignments using person names
      final assignments = <Map<String, dynamic>>[];

      item.assignments.forEach((person, percentage) {
        assignments.add({'person_name': person.name, 'percentage': percentage});
      });

      return {
        'name': item.name,
        'price': item.price,
        if (item.splitWays > 1) 'split_ways': item.splitWays,
        'assignments': assignments,
      };
    }).toList();
  }

  Future<Map<String, dynamic>> toggleBillItemClaim({
    required String billId,
    required int itemId,
    required String token,
    required String personName,
    int? splitWays,
    bool setSplitOnly = false,
  }) async {
    return _withStandardErrors(() async {
      final response = await http
          .post(
            Uri.parse('$baseUrl/api/bills/$billId/items/$itemId/claim'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'person_name': personName,
              if (splitWays != null) 'split_ways': splitWays,
              'set_split_only': setSplitOnly,
            }),
          )
          .timeout(_timeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ApiException(
          response.statusCode == 409
              ? 'Paid shares cannot be changed.'
              : 'Could not update claim.',
          statusCode: response.statusCode,
        );
      }
      final data = jsonDecode(response.body);
      if (data is! Map<String, dynamic>) {
        throw ApiException('Invalid bill response');
      }
      return data;
    });
  }

  Future<Map<String, dynamic>> splitBillUnclaimed({
    required String billId,
    required String token,
    List<String> participants = const [],
  }) async {
    return _withStandardErrors(() async {
      final response = await http
          .post(
            Uri.parse('$baseUrl/api/bills/$billId/split-unclaimed'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({'participants': participants}),
          )
          .timeout(_timeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ApiException(
          'Could not split unclaimed items.',
          statusCode: response.statusCode,
        );
      }
      final data = jsonDecode(response.body);
      if (data is! Map<String, dynamic>) {
        throw ApiException('Invalid bill response');
      }
      return data;
    });
  }

  Future<void> deleteSharedBill({
    required String billId,
    required String token,
  }) async {
    await _withStandardErrors(() async {
      final response = await http
          .delete(
            Uri.parse('$baseUrl/api/bills/$billId'),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(_timeout);
      if (response.statusCode != 200 && response.statusCode != 404) {
        throw ApiException(
          'Could not delete shared bill link.',
          statusCode: response.statusCode,
        );
      }
    });
  }

  Future<Map<String, dynamic>> createBillInTab({
    required int tabId,
    required String accessToken,
    required String name,
    required String paidByName,
    required String currencyCode,
    required double subtotal,
    required double tax,
    bool taxIncluded = false,
    double serviceCharge = 0.0,
    required double tipAmount,
    double tipPercentage = 0.0,
    required double total,
    double? cardOverrideTotal,
    int splitWays = 1,
    List<String> preAssignedNames = const [],
    List<Map<String, String>> paymentMethods = const [],
    List<Map<String, dynamic>> items = const [],
  }) async {
    return _withStandardErrors(() async {
      final body = <String, dynamic>{
        'name': name,
        'paid_by_name': paidByName,
        'currency_code': currencyCode.toUpperCase(),
        'subtotal': subtotal,
        'tax': tax,
        'tax_included': taxIncluded,
        'service_charge': serviceCharge,
        'tip_amount': tipAmount,
        'tip_percentage': tipPercentage,
        'total': total,
        if (cardOverrideTotal != null && cardOverrideTotal > 0)
          'card_override_total': cardOverrideTotal,
        'split_ways': splitWays < 1 ? 1 : splitWays,
        'lazy_mode': true,
        if (preAssignedNames.isNotEmpty) 'pre_assigned_names': preAssignedNames,
        if (paymentMethods.isNotEmpty) 'payment_methods': paymentMethods,
        if (items.isNotEmpty) 'items': items,
      };
      final response = await http
          .post(
            Uri.parse('$baseUrl/api/tabs/$tabId/bills'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $accessToken',
            },
            body: jsonEncode(body),
          )
          .timeout(_timeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        String msg = 'Failed to add expense to trip.';
        try {
          final parsed = jsonDecode(response.body) as Map<String, dynamic>;
          final err = parsed['error'] as String?;
          if (err != null && err.isNotEmpty) msg = err;
        } catch (_) {}
        throw ApiException(msg, statusCode: response.statusCode);
      }
      final data = jsonDecode(response.body) as Map<String, dynamic>?;
      final tabData = data?['tab'];
      if (tabData is Map<String, dynamic>) return tabData;
      throw ApiException('Invalid trip response.');
    });
  }

  Future<Map<String, dynamic>> toggleTabBillItemClaim({
    required int tabId,
    required int billId,
    required int itemId,
    required String accessToken,
    required String personName,
    int? splitWays,
    bool setSplitOnly = false,
  }) async {
    return _withStandardErrors(() async {
      final response = await http
          .post(
            Uri.parse('$baseUrl/api/tabs/$tabId/bills/$billId/items/$itemId/claim'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $accessToken',
            },
            body: jsonEncode({
              'person_name': personName,
              if (splitWays != null) 'split_ways': splitWays,
              'set_split_only': setSplitOnly,
            }),
          )
          .timeout(_timeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ApiException(
          'Could not update claim.',
          statusCode: response.statusCode,
        );
      }
      final data = jsonDecode(response.body);
      if (data is! Map<String, dynamic>) {
        throw ApiException('Invalid trip response.');
      }
      return data;
    });
  }

  Future<Map<String, dynamic>> splitTabBillUnclaimed({
    required int tabId,
    required int billId,
    required String accessToken,
    List<String> participants = const [],
  }) async {
    return _withStandardErrors(() async {
      final response = await http
          .post(
            Uri.parse('$baseUrl/api/tabs/$tabId/bills/$billId/split-unclaimed'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $accessToken',
            },
            body: jsonEncode({'participants': participants}),
          )
          .timeout(_timeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ApiException(
          'Could not split unclaimed items.',
          statusCode: response.statusCode,
        );
      }
      final data = jsonDecode(response.body);
      if (data is! Map<String, dynamic>) {
        throw ApiException('Invalid trip response.');
      }
      return data;
    });
  }

  Future<Map<String, dynamic>> createTabPayment({
    required int tabId,
    required String accessToken,
    required String from,
    required String to,
    required double amount,
  }) async {
    return _withStandardErrors(() async {
      final response = await http
          .post(
            Uri.parse('$baseUrl/api/tabs/$tabId/payments'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $accessToken',
            },
            body: jsonEncode({'from': from, 'to': to, 'amount': amount}),
          )
          .timeout(_timeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ApiException(
          'Could not record payment.',
          statusCode: response.statusCode,
        );
      }
      final data = jsonDecode(response.body);
      if (data is! Map<String, dynamic>) {
        throw ApiException('Invalid trip response.');
      }
      return data;
    });
  }

  Future<Map<String, dynamic>> deleteTabPayment({
    required int tabId,
    required int paymentId,
    required String accessToken,
  }) async {
    return _withStandardErrors(() async {
      final response = await http
          .delete(
            Uri.parse('$baseUrl/api/tabs/$tabId/payments/$paymentId'),
            headers: {'Authorization': 'Bearer $accessToken'},
          )
          .timeout(_timeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ApiException(
          'Could not undo payment.',
          statusCode: response.statusCode,
        );
      }
      final data = jsonDecode(response.body);
      if (data is! Map<String, dynamic>) {
        throw ApiException('Invalid trip response.');
      }
      return data;
    });
  }

  Future<void> deleteRemoteTab({
    required int tabId,
    required String accessToken,
  }) async {
    await _withStandardErrors(() async {
      final response = await http
          .delete(
            Uri.parse('$baseUrl/api/tabs/$tabId'),
            headers: {'Authorization': 'Bearer $accessToken'},
          )
          .timeout(_timeout);
      if (response.statusCode != 200 && response.statusCode != 404) {
        throw ApiException(
          'Could not delete shared trip link.',
          statusCode: response.statusCode,
        );
      }
    });
  }

  /// Creates a new tab on the backend
  Future<TabCreateResponse> createTab(
    String name,
    String description, {
    String? creatorDisplayName,
    String displayCurrency = 'USD',
  }) async {
    return _withStandardErrors(() async {
      final body = <String, dynamic>{
        'name': name,
        'description': description,
        'display_currency': displayCurrency,
      };
      if (creatorDisplayName != null && creatorDisplayName.isNotEmpty) {
        body['creator_display_name'] = creatorDisplayName;
      }

      final response = await http
          .post(
            Uri.parse('$baseUrl/api/tabs'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(_timeout);

      if (response.statusCode == 201) {
        final data = jsonDecode(response.body) as Map<String, dynamic>?;
        if (data == null) {
          throw ApiException('Failed to parse tab creation response');
        }
        return TabCreateResponse(
          tabId: data['tab_id'] as int? ?? 0,
          accessToken: data['access_token'] as String? ?? '',
          shareUrl: data['share_url'] as String? ?? '',
          memberToken: data['member_token'] as String?,
          memberId: data['member_id'] as int?,
        );
      } else {
        throw ApiException(
          'Failed to create tab',
          statusCode: response.statusCode,
        );
      }
    });
  }

  Future<void> updateTabDisplayCurrency(
    int tabId,
    String accessToken,
    String currencyCode, {
    String? memberToken,
  }) async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $accessToken',
    };
    if (memberToken != null && memberToken.isNotEmpty) {
      headers['X-Member-Token'] = memberToken;
    }
    final response = await http
        .patch(
          Uri.parse('$baseUrl/api/tabs/$tabId'),
          headers: headers,
          body: jsonEncode({'display_currency': currencyCode}),
        )
        .timeout(_timeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(
        'Failed to update tab currency',
        statusCode: response.statusCode,
      );
    }
  }

  /// Adds a bill to a tab on the backend
  Future<void> addBillToTab(
    int tabId,
    int billId,
    String accessToken, {
    required String billToken,
    String? memberToken,
  }) async {
    await _withStandardErrors(() async {
      final headers = <String, String>{
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $accessToken',
      };
      if (memberToken != null) {
        headers['X-Member-Token'] = memberToken;
      }

      final response = await http
          .post(
            Uri.parse('$baseUrl/api/tabs/$tabId/bills'),
            headers: headers,
            body: jsonEncode({'bill_id': billId, 'bill_token': billToken}),
          )
          .timeout(_timeout);

      if (response.statusCode != 200) {
        throw ApiException(
          'Failed to add bill to tab',
          statusCode: response.statusCode,
        );
      }
    });
  }

  /// Removes (detaches) a bill from a tab on the backend
  Future<void> removeBillFromTab(
    int tabId,
    int billId,
    String accessToken, {
    String? memberToken,
  }) async {
    await _withStandardErrors(() async {
      final headers = <String, String>{
        'Authorization': 'Bearer $accessToken',
      };
      if (memberToken != null && memberToken.isNotEmpty) {
        headers['X-Member-Token'] = memberToken;
      }

      final response = await http
          .delete(
            Uri.parse('$baseUrl/api/tabs/$tabId/bills/$billId'),
            headers: headers,
          )
          .timeout(_timeout);

      if (response.statusCode != 200 && response.statusCode != 404) {
        throw ApiException(
          'Failed to remove bill from tab',
          statusCode: response.statusCode,
        );
      }
    });
  }

  /// Finalizes a tab, locking it from further edits and creating settlements
  Future<List<SettlementResponse>> finalizeTab(
    int tabId,
    String accessToken, {
    String? memberToken,
  }) async {
    return _withStandardErrors(() async {
      final headers = <String, String>{'Authorization': 'Bearer $accessToken'};
      if (memberToken != null) {
        headers['X-Member-Token'] = memberToken;
      }

      final response = await http
          .post(
            Uri.parse('$baseUrl/api/tabs/$tabId/finalize'),
            headers: headers,
          )
          .timeout(_timeout);

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        return data
            .map(
              (json) =>
                  SettlementResponse.fromJson(json as Map<String, dynamic>),
            )
            .toList();
      } else {
        throw ApiException(
          'Failed to finalize tab',
          statusCode: response.statusCode,
        );
      }
    });
  }

  /// Gets settlements for a finalized tab
  Future<List<SettlementResponse>> getSettlements(
    int tabId,
    String accessToken,
  ) async {
    return _withStandardErrors(() async {
      final response = await http
          .get(
            Uri.parse('$baseUrl/api/tabs/$tabId/settlements'),
            headers: {'Authorization': 'Bearer $accessToken'},
          )
          .timeout(_timeout);

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        return data
            .map(
              (json) =>
                  SettlementResponse.fromJson(json as Map<String, dynamic>),
            )
            .toList();
      } else {
        throw ApiException(
          'Failed to get settlements',
          statusCode: response.statusCode,
        );
      }
    });
  }

  /// Toggles the paid status of a settlement
  Future<void> updateSettlement(
    int tabId,
    int settlementId,
    String accessToken,
    bool paid, {
    String? memberToken,
  }) async {
    await _withStandardErrors(() async {
      final headers = <String, String>{
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $accessToken',
      };
      if (memberToken != null && memberToken.isNotEmpty) {
        headers['X-Member-Token'] = memberToken;
      }
      final response = await http
          .patch(
            Uri.parse('$baseUrl/api/tabs/$tabId/settlements/$settlementId'),
            headers: headers,
            body: jsonEncode({'paid': paid}),
          )
          .timeout(_timeout);
      if (response.statusCode != 200) {
        throw ApiException(
          'Failed to update settlement',
          statusCode: response.statusCode,
        );
      }
    });
  }

  /// Joins a tab as a new member
  Future<TabJoinResponse> joinTab(
    int tabId,
    String accessToken,
    String displayName, {
    String? memberToken,
  }) async {
    return _withStandardErrors(() async {
      final headers = <String, String>{
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $accessToken',
      };
      if (memberToken != null && memberToken.isNotEmpty) {
        headers['X-Member-Token'] = memberToken;
      }
      final response = await http
          .post(
            Uri.parse('$baseUrl/api/tabs/$tabId/join'),
            headers: headers,
            body: jsonEncode({'display_name': displayName}),
          )
          .timeout(_timeout);

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body) as Map<String, dynamic>?;
        if (data == null) {
          throw ApiException('Failed to parse join tab response');
        }
        return TabJoinResponse(
          memberId: data['member_id'] as int? ?? 0,
          memberToken: data['member_token'] as String? ?? '',
          displayName: data['display_name'] as String? ?? '',
          role: data['role'] as String? ?? 'member',
        );
      } else {
        final message =
            response.statusCode == 403
                ? 'This invite is invalid or expired.'
                : response.statusCode == 404
                ? 'This tab no longer exists.'
                : 'Failed to join tab';
        throw ApiException(message, statusCode: response.statusCode);
      }
    });
  }

  Future<void> leaveTab(
    int tabId,
    String accessToken,
    String memberToken,
  ) async {
    await _withStandardErrors(() async {
      final response = await http
          .delete(
            Uri.parse('$baseUrl/api/tabs/$tabId/members/me'),
            headers: {
              'Authorization': 'Bearer $accessToken',
              'X-Member-Token': memberToken,
            },
          )
          .timeout(_timeout);
      if (response.statusCode != 200) {
        throw ApiException(
          response.statusCode == 400
              ? 'The tab creator cannot leave the tab.'
              : 'Could not leave this tab.',
          statusCode: response.statusCode,
        );
      }
    });
  }

  /// Gets members of a tab
  Future<List<TabMemberResponse>> getTabMembers(
    int tabId,
    String accessToken,
  ) async {
    return _withStandardErrors(() async {
      final response = await http
          .get(
            Uri.parse('$baseUrl/api/tabs/$tabId/members'),
            headers: {'Authorization': 'Bearer $accessToken'},
          )
          .timeout(_timeout);

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        return data
            .map(
              (json) =>
                  TabMemberResponse.fromJson(json as Map<String, dynamic>),
            )
            .toList();
      } else {
        throw ApiException(
          'Failed to get members',
          statusCode: response.statusCode,
        );
      }
    });
  }

  /// Fetches full tab data from the backend
  Future<Map<String, dynamic>> getTabData(int tabId, String accessToken) async {
    return _withStandardErrors(() async {
      final response = await http
          .get(
            Uri.parse('$baseUrl/api/tabs/$tabId'),
            headers: {'Authorization': 'Bearer $accessToken'},
          )
          .timeout(_timeout);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>?;
        if (data == null) {
          throw ApiException('Failed to parse tab data response');
        }
        return data;
      } else {
        throw ApiException(
          'Failed to get tab data',
          statusCode: response.statusCode,
        );
      }
    });
  }

  /// Builds the person_shares JSON structure
  List<Map<String, dynamic>> _buildPersonSharesJson(
    Map<Person, double> personShares,
    List<BillItem> items,
    double subtotal,
    double tax,
    double tipAmount,
    double total, {
    Set<String> paidPersonNames = const {},
  }) {
    final personSharesList = <Map<String, dynamic>>[];
    final normalizedPaid =
        paidPersonNames.map((name) => name.trim().toLowerCase()).toSet();

    personShares.forEach((person, totalAmount) {
      // Calculate this person's share of items
      final personItems = <Map<String, dynamic>>[];
      double subtotalForPerson = 0;

      for (final item in items) {
        final percentage = item.assignments[person];
        if (percentage != null && percentage > 0) {
          final itemAmount = item.price * percentage / 100;
          subtotalForPerson += itemAmount;

          personItems.add({
            'name': item.name,
            'amount': _roundCents(itemAmount),
            'is_shared': percentage < 99.99,
          });
        }
      }

      // Calculate proportional tax and tip against the full bill subtotal
      final denominator = subtotal > 0 ? subtotal : (total - tax - tipAmount);
      final proportion =
          denominator > 0 ? subtotalForPerson / denominator : 0.0;
      final taxShare = _roundCents(tax * proportion);
      final tipShare = _roundCents(tipAmount * proportion);

      personSharesList.add({
        'person_name': person.name,
        'items': personItems,
        'subtotal': _roundCents(subtotalForPerson),
        'tax_share': taxShare,
        'tip_share': tipShare,
        'total': _roundCents(totalAmount),
        'paid': normalizedPaid.contains(person.name.trim().toLowerCase()),
      });
    });

    return personSharesList;
  }
}

/// Response object from tab creation
class TabCreateResponse {
  final int tabId;
  final String accessToken;
  final String shareUrl;
  final String? memberToken;
  final int? memberId;

  TabCreateResponse({
    required this.tabId,
    required this.accessToken,
    required this.shareUrl,
    this.memberToken,
    this.memberId,
  });
}

/// Response object from joining a tab
class TabJoinResponse {
  final int memberId;
  final String memberToken;
  final String displayName;
  final String role;

  TabJoinResponse({
    required this.memberId,
    required this.memberToken,
    required this.displayName,
    required this.role,
  });
}

/// Response object for tab members
class TabMemberResponse {
  final int id;
  final String displayName;
  final String role;
  final String joinedAt;

  TabMemberResponse({
    required this.id,
    required this.displayName,
    required this.role,
    required this.joinedAt,
  });

  factory TabMemberResponse.fromJson(Map<String, dynamic> json) {
    return TabMemberResponse(
      id: (json['id'] as int?) ?? 0,
      displayName: json['display_name'] ?? '',
      role: json['role'] ?? 'member',
      joinedAt: json['joined_at'] ?? '',
    );
  }
}

/// Response object from bill upload
class BillUploadResponse {
  final int billId;
  final String accessToken;
  final String shareUrl;
  final ExchangeRateQuote exchangeRateQuote;
  final double usdTotal;

  BillUploadResponse({
    required this.billId,
    required this.accessToken,
    required this.shareUrl,
    this.exchangeRateQuote = const ExchangeRateQuote.usd(),
    this.usdTotal = 0,
  });

  factory BillUploadResponse.fromJson(Map<String, dynamic> json) {
    final currencyCode = json['currency_code'] as String? ?? 'USD';
    final quote = ExchangeRateQuote(
      currencyCode: currencyCode,
      usdRate: (json['usd_exchange_rate'] as num?)?.toDouble() ?? 1,
      rateDate: json['exchange_rate_date'] as String? ?? '',
      source: json['exchange_rate_source'] as String? ?? 'native-usd',
    );
    return BillUploadResponse(
      billId: json['bill_id'] as int? ?? 0,
      accessToken: json['access_token'] as String? ?? '',
      shareUrl: json['share_url'] as String? ?? '',
      exchangeRateQuote: quote,
      usdTotal: (json['usd_total'] as num?)?.toDouble() ?? 0,
    );
  }

  bool isAuthoritativeFor(String requestedCurrencyCode) {
    final requested = requestedCurrencyCode.trim().toUpperCase();
    if (requested.isEmpty || requested == 'USD') {
      return exchangeRateQuote.currencyCode == 'USD' &&
          exchangeRateQuote.usdRate == 1;
    }
    return exchangeRateQuote.currencyCode == requested &&
        exchangeRateQuote.isValid &&
        usdTotal.isFinite &&
        usdTotal > 0;
  }
}

/// Response object for tab settlements
class SettlementResponse {
  final int id;
  final int tabId;
  final String personName;
  final double amount;
  final bool paid;
  final String createdAt;

  SettlementResponse({
    required this.id,
    required this.tabId,
    required this.personName,
    required this.amount,
    required this.paid,
    required this.createdAt,
  });

  factory SettlementResponse.fromJson(Map<String, dynamic> json) {
    return SettlementResponse(
      id: (json['id'] as int?) ?? 0,
      tabId: (json['tab_id'] as int?) ?? 0,
      personName: json['person_name'] ?? '',
      amount: (json['amount'] ?? 0).toDouble(),
      paid: json['paid'] ?? false,
      createdAt: json['created_at'] ?? '',
    );
  }
}
