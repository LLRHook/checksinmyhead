# App Review Notes

## Overview

Billington lets people split dinner receipts and multi-payer group trips quickly without requiring accounts. Only the person creating the bill or trip needs the iOS app; friends can open the shared link in any web browser and tap what they had.

## What is new in 2.2.x

1. **Lazy-first Split a Bill**: Tap **Split a Bill** on the home screen to scan or enter a receipt right away with no upfront participant list. Share the generated link so friends claim items or split shared dishes and Ubers.
2. **Classic offline mode**: Tap **I'll split it myself** under Split a Bill to assign people and items directly on the phone (works offline and supports birthday/treat splitting).
3. **Custom split counts (up to 50 ways)**: Tap any item's **Split** chip (or the flat split row for Ubers/group expenses) to pick `Just me`, `2 ways` to `6 ways`, or **Custom** to enter any number up to 50.
4. **Multi-payer Trips & international receipts**: Create a trip with a locked settlement currency, add receipts or quick expenses from any payer, handle 160+ ISO currencies with exact card-charge overrides, and auto-detect tax-included receipts (VAT/MwSt/IGV/内税) so tax is never added twice.
5. **Offline receipt photo queue**: Receipt photos taken offline are stored locally, parsed once back online, and deleted from the device right after parsing.

## Review walkthrough

1. Open the app and tap **Split a Bill** on the home screen.
2. Scan a receipt or enter items manually (for example, tap an item's **Split** chip to split 3 ways or enter a custom count like 10).
3. On the summary screen, optionally select what you had, add a bill title, and tap **Create Link**.
4. Open the generated link in a browser or on a second device, enter a display name, tap items, review tax/tip totals, copy or open an external payment handle (Venmo, Zelle, etc.), and tap **Mark my share paid**.
5. To test Trips, go back to the home screen, tap **Trips**, create a trip with a currency, add an expense, and inspect the Fewer payments / By receipt settlement toggle.

Receipt scanning requires camera or photo library permission. Billington does not process payments; it only displays the payer's external payment handle and records self-reported paid status.
