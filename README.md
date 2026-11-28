# BluePair

**English** · [Português](README.pt-BR.md)

A macOS menu bar app that notices Bluetooth mice and keyboards in pairing mode nearby and pairs them with **one click**. Think Windows *Swift Pair*, for the Mac.

Without BluePair, pairing a new mouse or keyboard on macOS means opening **System Settings → Bluetooth**, waiting for the device to show up, clicking **Connect** and confirming a system alert. With BluePair you put the device in pairing mode and a small card shows up in the corner of the screen: click **Connect** and you're done.

[![CI](https://github.com/infezek/bluepair/actions/workflows/ci.yml/badge.svg)](https://github.com/infezek/bluepair/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/infezek/bluepair)](https://github.com/infezek/bluepair/releases/latest)

---

## Install

**Requirements:** macOS 14 (Sonoma) or newer, Apple Silicon or Intel.

### Easy way (one command)

Open **Terminal** and paste:

```bash
curl -fsSL https://raw.githubusercontent.com/infezek/bluepair/main/install.sh | bash
```

The script:
1. downloads the latest release from GitHub,
2. verifies the SHA-256 checksum,
3. quits BluePair if it's running,
4. installs it to `/Applications/BluePair.app` and launches it.

Run the same command again to **update**. Install a specific version with `... | bash -s -- 1.0.0`.

### Manual way (.dmg)

1. Download `BluePair-X.Y.Z.dmg` from the [latest release](https://github.com/infezek/bluepair/releases/latest).
2. Open it and drag **BluePair** to **Applications**.
3. On first launch macOS says it *can't verify the developer* (the app isn't notarized). Go to **System Settings → Privacy & Security** and click **Open Anyway**, or run:
   ```bash
   xattr -dr com.apple.quarantine /Applications/BluePair.app
   ```

The easy way skips step 3: files downloaded with `curl` aren't quarantined.

### After installing: permissions

BluePair lives in the **menu bar** (antenna icon, no Dock icon).

| Permission    | When it's requested                                  | Why                                              |
|---------------|------------------------------------------------------|--------------------------------------------------|
| Bluetooth     | First launch → click **Allow**                       | Scan for and connect to mice/keyboards           |
| Accessibility | Menu → **Enable one-click connect…**               | Automatically accept the macOS pairing alert     |

Accessibility is optional. Without it, BluePair still works, but you click the system's pairing alert yourself.

Turn on **Open at login** in the menu to start BluePair with your Mac.

---

## How to use

1. Put your mouse or keyboard in **pairing mode** (usually hold the Bluetooth/pair button until the LED blinks).
2. A card shows up in the corner of the screen with the device name, type and signal strength.
3. Click **Connect**.
   - **Mouse:** done.
   - **Keyboard:** type the code shown on the card into the keyboard and press **Enter**.
4. If you don't want that device: **Ignore for 10 minutes** or **Never show for this one**.

### Menu options

| Option                                   | What it does                                                         |
|------------------------------------------|----------------------------------------------------------------------|
| Search for devices                       | Scanning on/off                                                      |
| Seen now                                 | Devices seen recently; click one to connect even if it was snoozed   |
| Range                                    | How close a device must be to show the card: very close (-60 dBm), normal (-70), far (-85) |
| Popup position                           | Screen corner where the card appears                                 |
| Enable one-click connect…                | Grants Accessibility so the system alert is accepted automatically   |
| Include classic Bluetooth                | Also look for older (non-BLE) Bluetooth devices                      |
| Open at login                            | Launch at login                                                      |
| Show test popup                          | Shows a sample card                                                  |
| Clear ignored devices                    | Forgets "never show" choices                                         |

---

## How it works

- **BLE (Bluetooth Low Energy):** CoreBluetooth scans for advertisements with the HID service (`0x1812`) or Microsoft Swift Pair beacons. Devices the system already has connected are ignored. To pair, BluePair connects and reads characteristics, which makes macOS bond the device as a system HID device. During a pairing job it temporarily registers a pairing agent that accepts **only** the device you clicked.
- **Bluetooth Classic (optional):** IOBluetooth runs periodic inquiries for peripherals with the keyboard/mouse class and pairs through `IOBluetoothDevicePair`. Inquiries are spaced out because they briefly compete with Bluetooth audio.
- **One-click:** macOS shows its own pairing alert for BLE pairing that third-party apps can't answer programmatically. With Accessibility granted, BluePair presses that alert's accept button, but only for a short window right after you click **Connect**, and only if the alert looks like a Bluetooth pairing alert.
- **Popup:** a floating, non-activating panel (it doesn't steal focus from what you're typing). It closes by itself if the device stops advertising.

Logs: `~/Library/Logs/BluePair.log`.

### Languages

The app follows the macOS language (**System Settings → General → Language & Region**). Available: **English** (default) and **Portuguese**. Any other system language falls back to English.

To add a language, e.g. Spanish:
1. Copy `Resources/pt.lproj/` to `Resources/es.lproj/` and translate the values (keep the keys and the `%d`/`%@` placeholders).
2. Add `es` to `CFBundleLocalizations` in `Resources/Info.plist`.
3. Run `./scripts/check-l10n.sh`. It fails if a key is missing or stale, or if a placeholder doesn't match. CI runs the same check.

New strings go in `Sources/BluePair/L10n.swift` (key + English default), then in every `*.lproj/Localizable.strings` except English.

> BluePair uses private CoreBluetooth APIs (the pairing agent) that Apple could change in a future macOS release. That's one reason it's distributed outside the App Store.

---

## Build from source

Requires Xcode Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/infezek/bluepair.git
cd bluepair
./build.sh            # builds build/stage.noindex/BluePair.app
./build.sh --install  # builds, copies to /Applications and launches
./make-dmg.sh         # builds build/BluePair-<version>.dmg + .sha256
```

If an *Apple Development* or *Developer ID* certificate is in your keychain, `build.sh` signs with it. A stable signature keeps the Bluetooth and Accessibility permissions across rebuilds. Otherwise it signs ad-hoc.

### Project layout

```
Sources/BluePair/
  BluePairApp.swift     menu bar UI (SwiftUI MenuBarExtra)
  AppModel.swift        glue: scanners, filters (range/snooze/ignore), popup flow, settings
  BLEScanner.swift      BLE scan + pairing (CoreBluetooth)
  ClassicScanner.swift  Bluetooth Classic inquiry + pairing (IOBluetooth)
  AlertAccepter.swift   auto-accepts the system pairing alert (Accessibility API) + file log
  Popup.swift           floating corner card
  Device.swift          device model and type detection
  L10n.swift            all UI strings (keys + English defaults)
Resources/              Info.plist, AppIcon.icns, <lang>.lproj translations
Icon/                   icon source + generator script
scripts/                next-version.sh (semver from commits), check-l10n.sh (translation check)
install.sh              one-line installer/updater
.github/workflows/      CI and automatic releases
```

---

## Releases

Releases are fully automatic. Every merge to `main` reads the [Conventional Commits](https://www.conventionalcommits.org/) since the last tag and picks the next version:

| Commits since last release          | Result           |
|-------------------------------------|------------------|
| `feat!:` / `BREAKING CHANGE`        | major (2.0.0)    |
| `feat:`                             | minor (1.1.0)    |
| `fix:` / `perf:`                    | patch (1.0.1)    |
| only `chore`/`docs`/`ci`/`refactor` | no release       |

The pipeline then stamps that version into the app, builds the `.dmg` and its checksum, tags `vX.Y.Z` and publishes a GitHub Release. Branching and commit rules are in [CONTRIBUTING.md](CONTRIBUTING.md) (Portuguese).

---

## Uninstall

```bash
pkill -x BluePair
rm -rf /Applications/BluePair.app ~/Library/Logs/BluePair.log
defaults delete dev.local.bluepair 2>/dev/null
tccutil reset All dev.local.bluepair
```

If you enabled launch at login, turn it off in the menu first (or remove it in **System Settings → General → Login Items**).

## Troubleshooting

- **No device shows up:** make sure the device is in pairing mode and the Mac's Bluetooth is on. Try **Range → Far**. For older devices, enable **Include classic Bluetooth**.
- **Stopped working after an update:** releases are signed ad-hoc, so macOS may treat each version as a new app. Re-enable BluePair under **Privacy & Security → Bluetooth** and **Accessibility**. In Accessibility, remove it with **−** and enable it again from the menu.
- **Logs:** `open -a Console ~/Library/Logs/BluePair.log`
