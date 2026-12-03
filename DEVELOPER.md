# Disk Health for developers

How to build, test, translate and release Disk Health, and how it works. To install and use the app, see the [README](README.md).

## Requirements

- macOS 26 Tahoe or later
- Xcode 26, which compiles the Liquid Glass icon and the translations

## Project layout

| Path | Contents |
|:--|:--|
| `Sources/CDiskKit` | A small C shim around IOKit's S.M.A.R.T. plug-ins (NVMe and ATA) and `authopen` |
| `Sources/DiskHealthCore/Discovery` | Finding drives and volumes in the I/O Registry, reading S.M.A.R.T. and I/O counters |
| `Sources/DiskHealthCore/SMART` | Parsers for the NVMe health log and ATA attributes, and the attribute catalog |
| `Sources/DiskHealthCore/Analysis` | Grading, findings, health percentage and remaining-life estimates |
| `Sources/DiskHealthCore/History` | Per-drive history saved as JSON |
| `Sources/DiskHealthCore/Scan` | The read-only surface test |
| `Sources/DiskHealthCore/Samples` | Simulated sample drives, built from raw S.M.A.R.T. data |
| `Sources/DiskHealthCore/Updates` | Update signatures, trusted download hosts and the check schedule |
| `Sources/DiskHealth/App` | App entry point, menu commands, demo mode and the updater |
| `Sources/DiskHealth/Store` | App state, drive watching and notifications |
| `Sources/DiskHealth/Views` | SwiftUI windows, Liquid Glass helpers and the settings sheet |
| `Sources/DiskHealth/Report` | The PDF report |
| `Tests/DiskHealthCoreTests` | Parser, analyzer, history, scanner and updater tests |
| `Resources` | Info.plist, the String Catalogs, the Icon Composer icon and the README icon |
| `Scripts` | Translation, icon and update-signing tools |

## Build

You need Xcode 26, which compiles the Liquid Glass icon and the translations. Select it once:

```bash
sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
xcodebuild -runFirstLaunch
```

Then build:

| Command | What it does |
|:--|:--|
| `./build-app.sh` | Builds the universal, ad-hoc signed app into `build/Disk Health.app`, and `build/Disk-Health-<version>.dmg` with its update signature (`.dmg.sig`) |
| `./build-app.sh --open` | Also opens it |
| `swift test` | Runs the parser, analyzer, history, scanner and updater tests |
| `./Scripts/update-strings.sh` | Adds new text from the code to `Resources/Localizable.xcstrings` and lists anything untranslated |
| `./Scripts/check-strings.py` | Checks that every string is translated and keeps its placeholders |
| `swift Scripts/sign-update.swift sign <dmg> <version>` | Signs a disk image for the updater (`build-app.sh` does this when the key exists) |
| `./Scripts/make-icon.sh` | Re-renders the fallback icon, the README icon and previews of each appearance from `Resources/AppIcon.icon` |

The universal binary is two builds, one per architecture, each in its own folder (`.build/arm64`, `.build/x86_64`), merged with `lipo`. `swift build --arch arm64 --arch x86_64` isn't used because it breaks on packages with build plugins.

Run the built **.app**, not the bare binary: the bundle carries the translations, the icon and the notification identity. For quick checks, `swift run DiskHealth` also works, in English, without the icon, notifications or updates. The package opens in Xcode too (`open Package.swift`). There are no dependencies; the app uses only Apple frameworks.

Translations live in `Resources/Localizable.xcstrings`, and the Info.plist text (the app name and copyright line) in `Resources/InfoPlist.xcstrings`; edit them in Xcode's String Catalog editor or in the JSON. After changing user-facing text, run `./Scripts/update-strings.sh`, translate every new key into every language, then run `./Scripts/check-strings.py`, which must pass. Counts use plural variations. To add a language, translate every key into it and the build picks it up.

The icon is an Icon Composer document, `Resources/AppIcon.icon`, with Default, Dark, Clear and Tinted appearances. Open it in Icon Composer to adjust it. Its shapes are drawn by `Scripts/icon-layers.swift` (`./Scripts/make-icon.sh --layers` regenerates them).

## Release

Updates are signed: the app only installs a disk image whose signature matches the public key built into it (`UpdateSigning.publicKey` in `Sources/DiskHealthCore/Updates/UpdateSigning.swift`), so a forged or tampered download is rejected. The signed message includes the version, so an older image can't be passed off as a newer release.

1. One time: `swift Scripts/sign-update.swift keygen` creates the private key in `~/.com.advandz.diskhealth/` (outside this repository) and prints the public key to put in `UpdateSigning.swift`. Back the key up and never commit it. Losing it means existing installs can't be updated automatically.
2. Set the version (`CFBundleShortVersionString`, three parts such as `1.0.1`, and `CFBundleVersion`) in `Resources/Info.plist`. Edit the file directly: `PlistBuddy` and `plutil` rewrite it and drop the copyright comment.
3. Run `./build-app.sh`. It builds the app and DMG, signs the DMG into `build/Disk-Health-<version>.dmg.sig`, and checks that signature against the public key in the app. Anything that changes the DMG afterwards, such as notarizing or stapling, must happen before this step.
4. Commit, then tag and publish the release, attaching **both** files:

   ```bash
   git tag v1.0.1 && git push origin v1.0.1
   gh release create v1.0.1 build/Disk-Health-1.0.1.dmg build/Disk-Health-1.0.1.dmg.sig --title "Disk Health 1.0.1" --notes-file notes.md
   ```

The app checks the newest version tag (`vX.Y.Z`; pre-release tags are ignored) every time it starts, then once a day while it runs, or from **Disk Health → Check for Updates…**. A check that fails is retried an hour later. Automatic checks can be turned off in **Settings → Updates**. It shows the release notes and offers **Install Update**, **Later** or **Skip This Version**. Installing downloads the DMG over HTTPS from GitHub, verifies its signature before mounting it, checks the app inside (bundle ID, version and code signature), swaps it in place and relaunches. A release without the `.sig` file, or an app in a folder it can't write to, gets **View Release** instead. The repository has to stay public, or the updater can't see releases.

The build signs ad hoc with hardened runtime. `SIGN_IDENTITY="Developer ID Application: …" ./build-app.sh` signs with a Developer ID instead; the updater accepts either, as long as the bundle ID stays `com.advandz.diskhealth`.

## Command line

`--demo` opens the window with only made-up sample drives, as in the README screenshots. It doesn't read this Mac's drives, save history, send notifications or check for updates. Add `--light` or `--dark` to pick the appearance, and `-DemoDrive "<name>"` to pick the selected drive:

```bash
open "build/Disk Health.app" --args --demo --dark
```

Capture screenshots without the window shadow: `screencapture -o -x -l <window id> docs/screenshot-dark.png`.

To try another language once:

```bash
open "build/Disk Health.app" --args -AppleLanguages '(es-419)'
```

Write a PDF report from a script. The app opens, saves the report after the first drive scan, and quits, even if nothing matched. The report covers every drive, or those whose name or ID matches `-ExportReportDrive`. `-n` starts a new copy even if Disk Health is already open, and `-W` waits until it's done:

```bash
open -n -W "build/Disk Health.app" --args -ExportReportPDF ~/Desktop/disk-report.pdf
open -n -W "build/Disk Health.app" --args -ExportReportPDF ~/Desktop/ssd.pdf -ExportReportDrive "APPLE SSD"
```

To test the updater against your own feed instead of GitHub (it must serve GitHub's `tags` and `releases/tags/<tag>` paths, and must be on this Mac). Build a newer signed copy to serve with `VERSION=1.0.1 ./build-app.sh`:

```bash
open --env DISK_HEALTH_UPDATE_FEED=http://127.0.0.1:8765 "build/Disk Health.app"
```

The feed is read from the environment only, never from preferences, so a value saved in the app's settings can't redirect updates.

## How it works

| Source | Drives | Indicators |
|:--|:--|:--|
| **NVMe Health Log** (log page 02h, via Apple's `NVMeSMARTLib`) | Internal Apple SSDs, T2 Macs, Thunderbolt/PCIe NVMe | Critical-warning bits (spare, temperature, reliability, read-only, backup), percentage used (wear), available spare vs threshold, media & data-integrity errors, error-log entries, unsafe shutdowns, power cycles/hours, data read/written, time above warning/critical temperature, thermal throttling |
| **ATA S.M.A.R.T.** (via `ATASMARTLib`) | Internal SATA SSD/HDD; USB drives too if a SAT SMART driver is installed | Every attribute's normalized value vs threshold (pre-fail vs old-age), overall self-assessment, reallocated / pending / offline-uncorrectable sectors, reported uncorrectable errors, command timeouts, spin retries, end-to-end errors, CRC (cable) errors, NAND program/erase failures, SSD wear indicators (177/202/231/233/169…), load cycles, power-on age, self-test result, ATA error log count, SATA link speed |
| **I/O counters** (`IOBlockStorageDriver` statistics) | **All drives**, including USB sticks and SD cards | Read/write errors and retries since connected, average response time |
| **Surface read test** (optional, read-only) | All drives | Unreadable regions, very slow (weak) regions, latency distribution, throughput |
| **History** (stored locally) | All drives | Growth of defects over time, wear rate, observed daily usage, temperature chart |

How the results are graded:

- **Health %** starts from the drive's own wear indicator on SSDs, or 100 on HDDs. Each defect counter then applies a penalty, and serious findings cap the score, so a failing indicator never sits next to a high percentage.
- **Pre-Fail** needs an explicit critical indicator: 5 or more pending sectors or any growth in them, growing reallocated sectors or media errors, NVMe "reliability degraded" or "spare below threshold", unreadable regions in the surface test, or a failed self-test.
- **Failed** means the drive reports failure: its S.M.A.R.T. self-assessment failed, a pre-fail attribute crossed its threshold, or it went read-only.
- **Remaining life** for SSDs uses the wear rate measured over time once there's enough history, and before that, wear per power-on hour × daily usage (observed, or an assumed 8 h a day). For HDDs it uses power-on age against a typical service life, scaled by health, and is labeled low confidence. Drives without health data show "Not available" rather than a made-up number.
- **Confidence** shows how much data a report is based on: full S.M.A.R.T. gives high confidence, I/O counters alone give low confidence.

The surface test opens the raw disk read-only through Apple's `authopen`, which asks for an administrator password and passes the open file back to the app. The app never runs as root and never writes to the drive.

## Known limitations

- macOS doesn't pass S.M.A.R.T. commands through USB bridges or card readers without a third-party driver. For those drives the app relies on I/O error counters and the surface test, and labels the result low confidence. A SAT SMART driver, if installed, is picked up automatically.
- Automatic refreshes don't wake an idle hard drive: until it's used again, the app shows its last S.M.A.R.T. reading, for up to 12 hours. **Refresh** (⌘R) always reads every drive.
- The app isn't sandboxed, because macOS doesn't allow S.M.A.R.T. access from inside the App Sandbox. That's also why it's distributed here rather than on the Mac App Store.
- Health history is kept in `~/Library/Application Support/DiskHealth`, and nothing about your drives leaves your Mac. The only network request is the update check to GitHub.

## License

Copyright © 2026 Advandz Technologies, LLC. Released under the [MIT License](LICENSE).
