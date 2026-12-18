# PHANTOM LAB

Android companion app for authorized FiberHome HG6145F1 lab Wi-Fi assessment. On the home screen the app appears as **PHANTOM** with the website logo as its launcher icon.

PHANTOM LAB scans nearby Wi-Fi networks, identifies default FiberHome `fh_XXXXXX` / `fh_XXXXXX_5G` SSIDs, derives candidate default Wi-Fi passwords with the published CVE-2025-63353 formula, and connects **only** to routers that were explicitly added to the lab allowlist.

## Authorized lab scope

This app is built for routers supplied by an instructor in a university lab. It is not a tool for testing public, neighbour, or other third-party Wi-Fi networks.

Guardrails built into the app:

- **Explicit BSSID allowlist** — a router must be added in `LAB TARGETS` with its SSID and exact BSSID before it becomes testable. Matching is by exact BSSID, not SSID alone.
- **Read-only everything else** — scan results always list all nearby networks, but only allowlisted BSSIDs show the `LAB TARGET` tag. Tapping any other network only shows a message; no password is submitted and no connection is attempted.
- **Manual, per-target action** — no automatic testing, spraying, or batch connection attempts. The user taps one allowlisted target at a time.
- **Authorization confirmation** — the connection sheet requires an explicit checkbox confirming the router is instructor-provided and authorized before the connect button is enabled.
- **Success-only history** — connection history is recorded only after Android reports the lab network as available. It stores the SSID, BSSID, derived password, and timestamp, capped at 50 entries.

Only use this app on routers you are authorized to test, and follow your course/lab rules for any reporting.

## How it works

### Password derivation

For an SSID matching `^fh_([0-9a-fA-F]{6})(?:_(?:5G|5g))?$`:

```text
PSK = "wlan" + lowercase_hex(0xFFFFFF - int(XXXXXX, 16))
```

The six hex digits are zero-padded to six characters after subtraction. Examples:

| SSID | Derived password |
| --- | --- |
| `fh_a1f9d1` | `wlan5e062e` |
| `fh_e12540_5G` | `wlan1edabf` |
| `fh_ffffff` | `wlan000000` |
| `fh_000000` | `wlanffffff` |

The `_5G` suffix is optional and case-insensitive for the `G`; the `fh_` prefix must be lowercase.

### Scanning

`MainActivity.kt` exposes a native `MethodChannel("phantom/wifi")` (no third-party Wi-Fi plugin):

- `scan` requests the required permissions if missing, calls `WifiManager.startScan()`, waits for `SCAN_RESULTS_AVAILABLE_ACTION` with a 9-second fallback to cached results, and returns SSID, BSSID, signal level, frequency, capabilities, and timestamp.
- `connect` uses `WifiNetworkSpecifier.Builder().setSsid(...).setBssid(...).setWpa2Passphrase(...)` with `ConnectivityManager.requestNetwork(...)`.
- `disconnect` unregisters the app-scoped network callback.

### Connection behavior

- Connections are **app-scoped** via `WifiNetworkSpecifier`: Android binds traffic for this app's network requests to the lab router; it does not replace the device's full system Wi-Fi connection.
- Android shows its own system confirmation prompt before joining. The connection attempt also completes with an error if the router rejects the derived password, is out of range, or the user cancels the prompt.
- Only WPA2 passphrases are currently configured (`setWpa2Passphrase`). A router that is WPA3-only or uses a non-default Wi-Fi password will not connect. WPA2/WPA3 transition networks work with the derived WPA2 key.

### Secure storage

`flutter_secure_storage` stores three values in Android secure storage:

- `phantom_lab_targets_v1` — JSON list of allowlisted `{ssid, bssid}` targets.
- `phantom_lab_history_v1` — JSON list of successful `{ssid, bssid, password, connectedAt}` entries, most recent first, max 50.
- `flutter_secure_storage`'s own encryption keys.

`android:allowBackup="false"` is set so the data is not included in device backups.

## Project layout

```text
phantom_lab/
├── android/app/src/main/
│   ├── AndroidManifest.xml              # Wi-Fi/location permissions, label, allowBackup=false
│   └── kotlin/com/phantom/phantom_lab/
│       └── MainActivity.kt              # phantom/wifi MethodChannel (scan/connect/disconnect)
├── lib/
│   ├── main.dart                        # entry point
│   ├── app.dart                         # MaterialApp wiring
│   ├── models/
│   │   ├── history_entry.dart           # saved successful connection (JSON)
│   │   ├── lab_target.dart              # allowlisted SSID + BSSID
│   │   └── wifi_network.dart            # scan result + classification helpers
│   ├── screens/
│   │   ├── home_shell.dart              # tabs, storage wiring, state
│   │   ├── scan_screen.dart             # scan, filters, read-only vs LAB TARGET cards
│   │   ├── lab_targets_screen.dart      # add/remove allowlisted routers
│   │   └── history_screen.dart          # successful connections, copy, delete, clear
│   ├── services/
│   │   ├── fiberhome_wifi.dart          # SSID validation + password derivation
│   │   ├── wifi_service.dart            # Dart wrapper around the MethodChannel
│   │   ├── lab_target_store.dart        # secure storage for allowlist
│   │   └── history_store.dart           # secure storage for history
│   ├── widgets/
│   │   └── connect_sheet.dart           # derived password, authorization checkbox, connect
│   └── theme/phantom_theme.dart         # dark #050607 / #0AE6DA / #DEDFE6 theme
├── test/
│   ├── fiberhome_wifi_test.dart         # derivation vectors + validation
│   ├── lab_target_test.dart             # allowlist matching, JSON, classification
│   └── widget_test.dart                 # scan screen smoke test
└── pubspec.yaml
```

## Requirements

- Flutter 3.35.x (tested with Flutter 3.35.7 / Dart 3.9.2)
- Android SDK with platform/build-tools matching `flutter.compileSdkVersion`
- Android device or emulator (minSdk 29 / Android 10+)
- Android only — iOS does not allow arbitrary Wi-Fi scanning or programmatic joining, so iOS is not a target platform.

## Build and test

Run from the `phantom_lab` directory:

```powershell
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

The release APK is written to `build/app/outputs/flutter-apk/app-release.apk` (45.96 MB, signed with the scaffold's debug key for sideloading). A debug build (`flutter build apk --debug`) also works. `android/gradle.properties` is tuned to `-Xmx3G` / `org.gradle.workers.max=2` for machines with 8 GB RAM.

Install on a connected Android device:

```powershell
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

## Lab workflow

1. Get the authorized router's SSID (e.g. `fh_a1f9d1` or `fh_a1f9d1_5G`) and BSSID/MAC from your instructor.
2. Open **LAB TARGETS** (tune icon in the app bar or `ADD LAB TARGETS` on the scan screen) and add the SSID + BSSID.
3. Grant Location and Nearby Wi-Fi permissions when prompted. Android may also require device location services to be turned on for scan results to be returned.
4. On **SCAN**, tap **SCAN NEARBY NETWORKS**. The allowlisted router appears first with the `LAB TARGET` tag; other networks are read-only.
5. Tap the lab target, review the derived password, tick the authorization confirmation, and tap **CONNECT TO LAB ROUTER**.
6. Accept Android's system connection prompt. On success the app connects (app-scoped) and adds the entry to **HISTORY**.
7. Use **DISCONNECT** on the scan screen or disconnect in Android settings when finished.

To undo authorization for a router, remove it from **LAB TARGETS**.

## Limitations

- **WPA2 only** for connection (`setWpa2Passphrase`); WPA3-only / SAE networks are not supported.
- **App-scoped connection**: Android's `WifiNetworkSpecifier` does not make this the system-wide Wi-Fi network for other apps; the system prompt is required each time.
- **Location requirement**: Android requires location permission (and typically location services enabled) for Wi-Fi scan results.
- **SSID alone is never sufficient** for testing; the exact BSSID must be allowlisted.
- **Not verified on hardware yet**: `flutter analyze`, all 10 Dart tests, and the release APK build passed; `aapt` confirms the launcher label is `PHANTOM` and the icon is the adaptive website logo. Scanning/connecting behavior still needs a test on a real Android device with the instructor-provided router.
- **No credential brute force, packet capture, or admin login**: this app only derives default Wi-Fi keys for allowlisted lab routers and records successful connections.
- Only `fh_XXXXXX` / `fh_XXXXXX_5G` SSIDs are accepted for the allowlist; non-FiberHome or custom SSIDs are rejected at entry.

## Related work

The workspace also contains `fiberhome-passgen` (the web PHANTOM credential generator) and the FiberHome investigation notes (`fiberhome_admin_password_resolution_report.md`, `fiberhome_hg6145f1_troubleshooting_report.md`).
