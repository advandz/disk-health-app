<p align="center">
  <img src="Resources/AppIcon.png" width="128" height="128" alt="Disk Health app icon">
</p>

<h1 align="center">Disk Health</h1>

<p align="center">A native drive health monitor for macOS that goes beyond S.M.A.R.T. pass/fail, with a Liquid Glass design.</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/screenshot-dark.png">
    <img src="docs/screenshot-light.png" width="760" alt="Disk Health with sample drives in the sidebar and a degraded SATA SSD's health report on the right">
  </picture>
</p>

## Features

- **Every kind of drive:** NVMe and SATA SSDs, hard drives, USB drives and SD cards, internal and external
- **More than pass/fail:** a graded status (Excellent, Good, Needs Attention, Degraded, **Pre-Fail**, Failed), a health percentage, and findings with a recommendation for each
- **Remaining life** from the drive's measured wear rate, with projected endurance (TBW) and how confident the estimate is
- **Full S.M.A.R.T. details:** the NVMe health log or every ATA attribute against its threshold, and the drive's own short and extended self-tests
- **Surface read test** that finds unreadable and slow regions, without ever writing to the drive
- **History** of temperature, wear and defects, so growing problems are flagged early
- **Notifications** when a drive's health gets worse
- **PDF reports** for one drive or all of them
- **Automatic updates** from this repository's releases
- In English, Spanish, French, German, Italian, Portuguese (Brazil), Japanese, Korean and Chinese (Simplified), following your Mac's language

See [docs/FEATURES.md](docs/FEATURES.md) for the details.

## Install

Download the latest `Disk-Health-x.y.z.dmg` from [Releases](https://github.com/advandz/disk-health-app/releases), open it and drag **Disk Health** to **Applications**.

Requires macOS 26 Tahoe or later and runs natively on Apple silicon and Intel. It isn't notarized, so if macOS can't verify it, choose **Open Anyway** in **System Settings → Privacy & Security**.

## macOS Gatekeeper

Disk Health isn't notarized by Apple, so macOS Gatekeeper may stop it the first time you open it. You may see a message such as:

- “Disk Health” is damaged and can't be opened. You should move it to the Trash.
- “Disk Health” can't be opened because Apple cannot check it for malicious software.
- “Disk Health” is not safe to open.

The download isn't corrupt. macOS marks every app downloaded from the internet as quarantined, and Gatekeeper blocks quarantined apps that aren't notarized.

**To open it**

1. Drag **Disk Health** to **Applications**, then open it. When macOS blocks it, click **Done** (not **Move to Trash**).
2. Open **System Settings → Privacy & Security** and scroll down to **Security**.
3. Next to the message about Disk Health, click **Open Anyway**, then confirm with your password or Touch ID.

**If it says the app is damaged**

That message has no **Open Anyway** button. Remove the quarantine flag in Terminal, then open the app normally:

```bash
xattr -dr com.apple.quarantine "/Applications/Disk Health.app"
```

If the app isn't in **Applications**, use its actual path. Only do this for a copy you downloaded from this repository's [Releases](https://github.com/advandz/disk-health-app/releases) page.

## Build from source

Needs Xcode 26, which compiles the icon and translations.

```bash
./scripts/build-app.sh    # builds build/Disk Health.app and build/Disk-Health-<version>.dmg
```

## Release

Updates are signed: the app only installs a disk image whose signature matches the public key built into it (`Updater.signingPublicKey` in `Sources/DiskHealth/App/Updater.swift`), so a forged or tampered download is rejected.

1. One time: `swift scripts/update-signing.swift generate` creates the private key in `~/.com.advandz.diskhealth/` (outside this repository) and prints the public key to put in `Updater.signingPublicKey`. Back the key up and never commit it. Losing it means existing installs can't be updated automatically.
2. Set `VERSION` in `scripts/build-app.sh`.
3. Run `./scripts/build-app.sh`. It builds the app and DMG and signs the DMG, writing `build/Disk-Health-<version>.dmg.sig`.
4. Tag and publish, attaching **both** files:

   ```bash
   git tag v1.0.1 && git push origin v1.0.1
   gh release create v1.0.1 build/Disk-Health-1.0.1.dmg build/Disk-Health-1.0.1.dmg.sig --title "Disk Health 1.0.1"
   ```

The app finds the newest version tag and offers to install the DMG attached to its release, after checking its signature. A release without the `.sig` file isn't installed automatically; the app sends people to the release page instead.

## License

Copyright © 2026 Advandz Technologies, LLC. Released under the [MIT License](LICENSE.md).
