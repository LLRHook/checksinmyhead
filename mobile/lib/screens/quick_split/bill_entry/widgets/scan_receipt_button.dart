// Billington: Privacy-first receipt spliting
//     Copyright (C) 2025  Kruski Ko.
//     Email us: checkmateapp@duck.com

//     This program is free software: you can redistribute it and/or modify
//     it under the terms of the GNU General Public License as published by
//     the Free Software Foundation, either version 3 of the License, or
//     (at your option) any later version.

//     This program is distributed in the hope that it will be useful,
//     but WITHOUT ANY WARRANTY; without even the implied warranty of
//     MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
//     GNU General Public License for more details.

//     You should have received a copy of the GNU General Public License
//     along with this program.  If not, see <https://www.gnu.org/licenses/>.

import 'package:checks_frontend/models/tab.dart';
import 'package:checks_frontend/screens/quick_split/bill_entry/models/bill_data.dart';
import 'package:checks_frontend/screens/quick_split/bill_entry/widgets/receipt_review_sheet.dart';
import 'package:checks_frontend/services/api_service.dart';
import 'package:checks_frontend/services/offline_receipt_queue.dart';
import 'package:checks_frontend/services/receipt_api_service.dart';
import 'package:checks_frontend/services/receipt_parser.dart';
import 'package:checks_frontend/widgets/billington_pixel_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

/// A button that triggers receipt scanning via camera or gallery,
/// uploads the image to the backend for AI-powered parsing, and lets
/// the user review parsed results before applying to BillData.
class ScanReceiptButton extends StatefulWidget {
  final AppTab? tab;

  const ScanReceiptButton({super.key, this.tab});

  @override
  State<ScanReceiptButton> createState() => _ScanReceiptButtonState();
}

class _ScanReceiptButtonState extends State<ScanReceiptButton> {
  bool _isProcessing = false;
  final _receiptApi = ReceiptApiService();

  Future<void> _scanReceipt() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => const _ImageSourceSheet(),
    );

    if (source == null || !mounted) return;

    final XFile? pickedFile;
    try {
      final picker = ImagePicker();
      pickedFile = await picker.pickImage(
        source: source,
        maxWidth: 1500,
        imageQuality: 75,
        preferredCameraDevice: CameraDevice.rear,
      );
    } on PlatformException catch (e) {
      if (!mounted) return;
      if (e.code == 'camera_access_denied') {
        _showError(
          'Camera access is turned off. Enable it in iOS Settings or choose from library.',
        );
      } else if (e.code == 'photo_access_denied') {
        _showError(
          'Photo library access is turned off. Enable it in iOS Settings.',
        );
      } else {
        _showError(
          'Camera is unavailable on this device. Try choosing a photo from library.',
        );
      }
      return;
    }

    if (pickedFile == null || !mounted) return;

    setState(() => _isProcessing = true);
    HapticFeedback.mediumImpact();

    try {
      final parsed = await _receiptApi.parseReceipt(pickedFile.path);

      if (!mounted) return;
      setState(() => _isProcessing = false);

      if (parsed.items.isEmpty &&
          parsed.subtotal == null &&
          parsed.tax == null) {
        _showError('Could not detect receipt items. Try a clearer photo.');
        return;
      }

      if (!mounted) return;
      final confirmed = await showModalBottomSheet<ParsedReceipt>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (context) => ReceiptReviewSheet(receipt: parsed),
      );

      if (confirmed != null && mounted) {
        final billData = Provider.of<BillData>(context, listen: false);
        billData.populateFromScan(confirmed);
        HapticFeedback.heavyImpact();
        if (billData.currencyCode != 'USD') {
          final targetCurrency = billData.currencyCode;
          billData.setExchangeRateLoading();
          try {
            final quote = await ApiService().getExchangeRate(targetCurrency);
            if (billData.currencyCode == targetCurrency) {
              billData.setExchangeRateQuote(quote);
            }
          } on ApiException catch (error) {
            if (billData.currencyCode == targetCurrency) {
              billData.setExchangeRateError(error.message);
            }
          }
        }
      }
    } on ReceiptParseException catch (e) {
      if (mounted) {
        setState(() => _isProcessing = false);
        if (e.isNetworkError) {
          try {
            await OfflineReceiptQueue.instance.enqueue(
              sourceImagePath: pickedFile.path,
              targetTabBackendId: widget.tab?.backendId,
              targetTabAccessToken: widget.tab?.accessToken,
              targetTabLocalId: widget.tab?.id,
              targetTabName: widget.tab?.name,
              targetTabCurrency: widget.tab?.displayCurrency,
            );
            if (mounted) {
              _showError(
                'Offline — receipt saved to queue. Parse it when back online (photo auto-deletes after scan).',
              );
            }
            return;
          } catch (_) {}
        }
        _showError(e.message);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isProcessing = false);
        _showError('Failed to process receipt. Please try again.');
      }
    }
  }

  void _showError(String message) {
    HapticFeedback.vibrate();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.error_outline, color: Colors.white, size: 18),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
        behavior: SnackBarBehavior.floating,
        width: MediaQuery.of(context).size.width * 0.9,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return PixelCard(
      onTap: _isProcessing ? null : _scanReceipt,
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 18),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: colorScheme.primary.withValues(alpha: .12),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: colorScheme.primary.withValues(alpha: .4),
              ),
            ),
            child:
                _isProcessing
                    ? SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: colorScheme.primary,
                      ),
                    )
                    : Icon(
                      Icons.document_scanner_outlined,
                      color: colorScheme.primary,
                      size: 22,
                    ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _isProcessing ? 'Scanning Receipt...' : 'Scan Receipt',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Auto-fill from photo · works offline with queue',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            Icons.chevron_right,
            color: colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}

/// Bottom sheet for choosing between camera and gallery.
class _ImageSourceSheet extends StatelessWidget {
  const _ImageSourceSheet();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final brightness = Theme.of(context).brightness;

    return Container(
      decoration: BoxDecoration(
        color: brightness == Brightness.dark
            ? colorScheme.surface
            : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: colorScheme.onSurface.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Scan Receipt',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 16),
            ListTile(
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: colorScheme.primary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.camera_alt, color: colorScheme.primary),
              ),
              title: const Text('Camera'),
              subtitle: const Text('Take a photo of the receipt'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: colorScheme.primary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.photo_library, color: colorScheme.primary),
              ),
              title: const Text('Gallery'),
              subtitle: const Text('Choose from photo library'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}
