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

import 'dart:convert';
import 'dart:io';

import 'package:checks_frontend/services/receipt_api_service.dart';
import 'package:checks_frontend/services/receipt_parser.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A receipt photo saved locally on-device while offline (e.g. abroad).
/// The local image file is deleted immediately after successful parsing.
class QueuedReceiptScan {
  final String id;
  final String localImagePath;
  final String createdAtIso;
  final int? targetTabBackendId;
  final String? targetTabAccessToken;
  final int? targetTabLocalId;
  final String? targetTabName;
  final String? targetTabCurrency;
  final String? paidByName;

  const QueuedReceiptScan({
    required this.id,
    required this.localImagePath,
    required this.createdAtIso,
    this.targetTabBackendId,
    this.targetTabAccessToken,
    this.targetTabLocalId,
    this.targetTabName,
    this.targetTabCurrency,
    this.paidByName,
  });

  bool get isForTab =>
      targetTabBackendId != null &&
      targetTabAccessToken != null &&
      targetTabAccessToken!.isNotEmpty;

  Map<String, dynamic> toJson() => {
    'id': id,
    'local_image_path': localImagePath,
    'created_at_iso': createdAtIso,
    if (targetTabBackendId != null) 'target_tab_backend_id': targetTabBackendId,
    if (targetTabAccessToken != null)
      'target_tab_access_token': targetTabAccessToken,
    if (targetTabLocalId != null) 'target_tab_local_id': targetTabLocalId,
    if (targetTabName != null) 'target_tab_name': targetTabName,
    if (targetTabCurrency != null) 'target_tab_currency': targetTabCurrency,
    if (paidByName != null) 'paid_by_name': paidByName,
  };

  factory QueuedReceiptScan.fromJson(Map<String, dynamic> json) {
    return QueuedReceiptScan(
      id: json['id'] as String? ?? '',
      localImagePath: json['local_image_path'] as String? ?? '',
      createdAtIso: json['created_at_iso'] as String? ?? '',
      targetTabBackendId: (json['target_tab_backend_id'] as num?)?.toInt(),
      targetTabAccessToken: json['target_tab_access_token'] as String?,
      targetTabLocalId: (json['target_tab_local_id'] as num?)?.toInt(),
      targetTabName: json['target_tab_name'] as String?,
      targetTabCurrency: json['target_tab_currency'] as String?,
      paidByName: json['paid_by_name'] as String?,
    );
  }
}

/// Manages receipt photos queued locally while offline.
/// Local image files are deleted immediately after successful parsing.
class OfflineReceiptQueue {
  OfflineReceiptQueue._();

  static final OfflineReceiptQueue instance = OfflineReceiptQueue._();

  static const _prefsKey = 'offline_receipt_queue_v1';

  final ValueNotifier<List<QueuedReceiptScan>> queueNotifier =
      ValueNotifier<List<QueuedReceiptScan>>(const []);

  Future<Directory> Function()? directoryProviderForTesting;

  Future<Directory> _queueDirectory() async {
    if (directoryProviderForTesting != null) {
      final dir = await directoryProviderForTesting!();
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      return dir;
    }
    final supportDir = await getApplicationSupportDirectory();
    final queueDir = Directory(p.join(supportDir.path, 'offline_receipt_queue'));
    if (!await queueDir.exists()) {
      await queueDir.create(recursive: true);
    }
    return queueDir;
  }

  Future<List<QueuedReceiptScan>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw == null || raw.isEmpty) {
      queueNotifier.value = const [];
      return const [];
    }
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      final list =
          decoded
              .whereType<Map<String, dynamic>>()
              .map(QueuedReceiptScan.fromJson)
              .where((item) => item.id.isNotEmpty && item.localImagePath.isNotEmpty)
              .toList();
      queueNotifier.value = List.unmodifiable(list);
      return list;
    } catch (_) {
      queueNotifier.value = const [];
      return const [];
    }
  }

  Future<void> _save(List<QueuedReceiptScan> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _prefsKey,
      jsonEncode(items.map((item) => item.toJson()).toList()),
    );
    queueNotifier.value = List.unmodifiable(items);
  }

  Future<QueuedReceiptScan> enqueue({
    required String sourceImagePath,
    int? targetTabBackendId,
    String? targetTabAccessToken,
    int? targetTabLocalId,
    String? targetTabName,
    String? targetTabCurrency,
    String? paidByName,
  }) async {
    final current = await load();
    final dir = await _queueDirectory();
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    final ext = p.extension(sourceImagePath).isNotEmpty
        ? p.extension(sourceImagePath)
        : '.jpg';
    final destPath = p.join(dir.path, 'scan_$id$ext');
    await File(sourceImagePath).copy(destPath);

    final scan = QueuedReceiptScan(
      id: id,
      localImagePath: destPath,
      createdAtIso: DateTime.now().toUtc().toIso8601String(),
      targetTabBackendId: targetTabBackendId,
      targetTabAccessToken: targetTabAccessToken,
      targetTabLocalId: targetTabLocalId,
      targetTabName: targetTabName,
      targetTabCurrency: targetTabCurrency,
      paidByName: paidByName,
    );

    final updated = [...current, scan];
    await _save(updated);
    return scan;
  }

  /// Parses the queued photo with [api] (or [ReceiptApiService]), then
  /// immediately deletes the local image file from disk and removes the entry.
  Future<ParsedReceipt> processScan(
    QueuedReceiptScan scan, {
    ReceiptApiService? api,
  }) async {
    final file = File(scan.localImagePath);
    if (!await file.exists()) {
      await discardScan(scan.id);
      throw ReceiptParseException(
        'Queued receipt photo was already removed from this device.',
      );
    }

    final service = api ?? ReceiptApiService();
    final parsed = await service.parseReceipt(scan.localImagePath);

    // Privacy rule: delete the local photo file immediately after successful parse.
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Best-effort cleanup; still drop queue metadata below.
    }

    final current = await load();
    await _save(current.where((item) => item.id != scan.id).toList());
    return parsed;
  }

  Future<void> discardScan(String id) async {
    final current = await load();
    QueuedReceiptScan? target;
    for (final item in current) {
      if (item.id == id) {
        target = item;
        break;
      }
    }
    if (target != null) {
      try {
        final file = File(target.localImagePath);
        if (await file.exists()) {
          await file.delete();
        }
      } catch (_) {}
    }
    await _save(current.where((item) => item.id != id).toList());
  }
}
