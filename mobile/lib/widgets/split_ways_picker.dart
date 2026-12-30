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

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const List<int> kSplitWaysPresets = [1, 2, 3, 4, 5, 6];
const int kMaxSplitWays = 50;

int clampSplitWays(int ways) => ways.clamp(1, kMaxSplitWays);

String formatSplitWaysLabel(int ways) => ways <= 1 ? 'Just me' : '$ways ways';

String formatSplitWaysBadge(int ways) => ways <= 1 ? 'Split' : '$ways ways';

/// Opens a bottom sheet letting users pick 1..6 ways in one tap or enter any
/// custom split count between 7 and 50.
Future<int?> showSplitWaysSheet(
  BuildContext context, {
  required int currentWays,
  String? itemName,
}) {
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder:
        (sheetContext) => _SplitWaysSheet(
          currentWays: clampSplitWays(currentWays),
          itemName: itemName,
        ),
  );
}

class _SplitWaysSheet extends StatefulWidget {
  final int currentWays;
  final String? itemName;

  const _SplitWaysSheet({required this.currentWays, this.itemName});

  @override
  State<_SplitWaysSheet> createState() => _SplitWaysSheetState();
}

class _SplitWaysSheetState extends State<_SplitWaysSheet> {
  late final TextEditingController _customController;
  String? _error;

  @override
  void initState() {
    super.initState();
    _customController = TextEditingController(
      text: widget.currentWays > 6 ? '${widget.currentWays}' : '',
    );
  }

  @override
  void dispose() {
    _customController.dispose();
    super.dispose();
  }

  void _applyCustom() {
    final parsed = int.tryParse(_customController.text.trim());
    if (parsed == null || parsed < 1) {
      setState(() => _error = 'Enter a number from 1 to $kMaxSplitWays.');
      return;
    }
    Navigator.of(context).pop(clampSplitWays(parsed));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Split how many ways?',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          if (widget.itemName != null && widget.itemName!.trim().isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              widget.itemName!.trim(),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final ways in kSplitWaysPresets)
                ChoiceChip(
                  label: Text(formatSplitWaysLabel(ways)),
                  selected: widget.currentWays == ways,
                  onSelected: (_) {
                    HapticFeedback.selectionClick();
                    Navigator.of(context).pop(ways);
                  },
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _customController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _applyCustom(),
                  decoration: InputDecoration(
                    labelText: 'Custom (7 to $kMaxSplitWays)',
                    hintText: 'e.g. 10',
                    errorText: _error,
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              ElevatedButton(
                onPressed: _applyCustom,
                child: const Text('Apply'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Inline preset chip row (`Just me`, `2 ways`..`6 ways`, plus `Custom`).
class SplitWaysChipRow extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChanged;
  final String? itemName;

  const SplitWaysChipRow({
    super.key,
    required this.value,
    required this.onChanged,
    this.itemName,
  });

  @override
  Widget build(BuildContext context) {
    final normalized = clampSplitWays(value);
    final isCustom = normalized > 6;

    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        for (final ways in kSplitWaysPresets)
          ChoiceChip(
            label: Text(formatSplitWaysLabel(ways)),
            selected: normalized == ways,
            onSelected: (_) {
              HapticFeedback.selectionClick();
              onChanged(ways);
            },
          ),
        ChoiceChip(
          label: Text(isCustom ? '$normalized ways' : 'Custom'),
          selected: isCustom,
          onSelected: (_) async {
            final chosen = await showSplitWaysSheet(
              context,
              currentWays: normalized,
              itemName: itemName,
            );
            if (chosen != null) onChanged(chosen);
          },
        ),
      ],
    );
  }
}
