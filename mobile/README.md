# Billington mobile (Flutter, iOS)

Install Xcode, an iOS simulator, CocoaPods **1.16.2** and Flutter **3.41.5** (see the
[Flutter macOS guide](https://docs.flutter.dev/get-started/install/macos); run
`flutter doctor -v` to diagnose setup issues).

## Project Setup

1. **Install dependencies** from `mobile/`:
   Flutter **3.41.5** matches the canonical validation SDK pin in `.github/workflows/checks.yml`. The
   committed lock includes that SDK's exact framework/test dependencies. Verify
   acquisition without rewriting it:
   ```bash
   flutter pub get --enforce-lockfile
   flutter analyze
   flutter test
   ```
   For an approved dependency change, use ordinary `flutter pub get` to generate
   the lock, review its package/checksum diff, then rerun enforced acquisition.

2. **Set up the iOS project:**
   ```bash
   cd ios
   pod install --deployment
   cd ..
   ```

The root `./dev.sh setup` performs all three locked acquisitions explicitly using
Flutter 3.41.5 and CocoaPods 1.16.2 (the committed Podfile.lock version). It preserves
existing environment files. Ordinary `./dev.sh` uses `--no-pub` and guards against
implicit CocoaPods acquisition; rerun setup if Flutter detects changed native state.
It chooses the sole booted iOS simulator or `BILLINGTON_SIMULATOR_ID`, reports ambiguity,
and never erases/shuts down a device. Use `./dev.sh --no-mobile` for backend/web only.

## Running the Application

1. **Open the iOS project in Xcode:**
   ```bash
   open ios/Runner.xcworkspace
   ```

2. **Configure signing in Xcode:**
   - Select the "Runner" project in the Project Navigator
   - Select the "Runner" target
   - Go to "Signing & Capabilities" tab
   - Check "Automatically manage signing"
   - Select your Apple Developer team
   - Update the Bundle Identifier to something unique
   
   - [If you can't find the "Signing & Capabilities" tab, click here](https://stackoverflow.com/questions/72420093/signing-and-capabilities-tab-missing-in-xcode) 

3. **Run the application from the command line:**
   ```bash
   # From the repository root after locked ./dev.sh setup:
   BILLINGTON_SIMULATOR_ID=<available-iOS-UDID> ./dev.sh
   # Or from mobile/ with an explicitly selected, already prepared target:
   flutter run --no-pub -d <device-id>
   ```

## Updating Flutter

Coordinate SDK updates with the CI, TestFlight and App Store workflow pins, then
regenerate and verify the lock under the chosen SDK. For missing or stale CocoaPods
state, use CocoaPods 1.16.2 and rerun root `./dev.sh setup`; `pod install --deployment`
reports lock mismatches.

## Receipt scan boundaries

Each manual scan owns one native HTTP client and a 45-second deadline covering file
setup, upload, the entire decoded response and parsing. Timeout, cancellation and
screen disposal request abort/close; a later manual attempt gets a fresh client. The
original upload subscription is retained, canceled and joined before the attempt
settles, including asynchronous cleanup after stream errors. `ReceiptIoClient` retains
valid upstream/relay handles during SDK TLS handoff and joins setup, paired loopback
acceptance, pumps and teardown. Acceptance matches the initiated local endpoint and
fails finitely at eight unmatched accepted endpoints per attempt. SDK DNS/staggered
setup ownership and physical-platform behavior still limit full native certification.
Redirects and automatic retries are disabled. Decoded bodies are capped at 1 MiB,
including error responses. Errors use finite local messages and retain the rate-limit
UX without displaying provider/server content.

`ParsedReceipt` owns bounded JSON preflight, field validation and checked expansion to
at most 500 review/application lines. Review and `BillData` use the same expansion;
invalid direct or reviewed candidates leave bill state/controllers unchanged. Existing
two-decimal distribution and versioned JPY remain separate concerns. Receipt review
retains currency evidence; explicit receipt-currency confirmation is required after a
scan, including ambiguous dollar evidence. Preview-rate failure does not block a valid
native-currency receipt from continuing or saving locally.
See [local mobile OCR verification](../docs/mobile-ocr-verification.md) for loopback native
I/O, TLS, fixture regeneration, widget disposal, negative controls and evidence limits.
Local unsigned QA uses `--no-codesign`; unit/debug/unsigned QA needs no TestFlight version bump.
Release `ApiConfig` still selects the hosted API; the test-only constructor is not a
production configuration override.


## Durable receipt save and recovery

Done confirms a name before writing anything. `RecentBillsManager.saveReceipt`
commits one native receipt with a stable operation handle, ordered immutable create
snapshot/version, nonsecret key locator and optional destination intent. All resume,
history/launch retry and tab additions use that owner and the same exact Drift ID.
A valid persisted201 response atomically checkpoints source link, remote ID, frozen
quote and authoritative USD total before presentation or attachment. Failed HTTP,
checkpoint, attachment or presentation leaves truthful saved/pending state.
New durable rows record their insertion time explicitly; this does not rewrite old
history. A remote Trip import protects its entire incoming set and commits all rows
with the tab's local IDs, or rolls the pass back. The30-row limit and pending/referenced
receipt protection remain. Full history and read/cache/parse errors end loading with
an explicit retry, without presenting partial balances or a finalization preview.

The iOS adapter generates32 bytes with Security and stores only the recovery capability
in device-only unlocked Keychain. Drift does not hold that capability. This does not
encrypt existing bearer URLs. Missing keys after an attempted publication block retry
rather than replacing the identity; unsupported platforms cannot publish via a fallback.
History/imported snapshots without creation authority require review and never auto-post.
The current unsigned simulator Keychain gate is blocked by missing entitlement; no
signing/provisioning change is authorized. Keyed release publication is disabled in
source until a separately reviewed native/source-floor/old-writer-drain qualification.

See [the mobile save procedure](../docs/mobile-save-verification.md).
