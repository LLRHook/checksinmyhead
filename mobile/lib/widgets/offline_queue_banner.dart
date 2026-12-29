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

import 'package:checks_frontend/services/offline_receipt_queue.dart';
import 'package:checks_frontend/widgets/billington_pixel_card.dart';
import 'package:flutter/material.dart';

/// Shows a compact amber banner whenever receipt photos are queued offline.
class OfflineQueueBanner extends StatelessWidget {
  final int? filterTabBackendId;
  final Future<void> Function(QueuedReceiptScan scan) onParseScan;
  final EdgeInsetsGeometry? margin;

  const OfflineQueueBanner({
    super.key,
    this.filterTabBackendId,
    required this.onParseScan,
    this.margin,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? BillingtonPalette.amberDark : BillingtonPalette.amberLight;

    return ValueListenableBuilder<List<QueuedReceiptScan>>(
      valueListenable: OfflineReceiptQueue.instance.queueNotifier,
      builder: (context, items, _) {
        final visible =
            filterTabBackendId == null
                ? items
                : items
                    .where((s) => s.targetTabBackendId == filterTabBackendId)
                    .toList();
        if (visible.isEmpty) return const SizedBox.shrink();

        final next = visible.first;
        return PixelCard(
          margin: margin,
          color: bg,
          borderColor: BillingtonPalette.amberBorder,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              const Icon(
                Icons.cloud_off_rounded,
                size: 18,
                color: BillingtonPalette.amberBorder,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${visible.length} offline receipt${visible.length == 1 ? '' : 's'} queued',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: isDark ? Colors.white : BillingtonPalette.borderLight,
                      ),
                    ),
                    Text(
                      next.targetTabName != null
                          ? 'For ${next.targetTabName} · auto-deletes after scan'
                          : 'Photo auto-deletes after parsing',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: BillingtonPalette.mutedInk(context),
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => onParseScan(next),
                style: TextButton.styleFrom(
                  foregroundColor: BillingtonPalette.amberBorder,
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                child: const Text(
                  'Parse',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                tooltip: 'Discard queued receipt',
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  Icons.close,
                  size: 18,
                  color: BillingtonPalette.mutedInk(context),
                ),
                onPressed: () => OfflineReceiptQueue.instance.discardScan(next.id),
              ),
            ],
          ),
        );
      },
    );
  }
}
