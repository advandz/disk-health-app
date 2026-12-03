<p align="center">
  <img src="Resources/AppIcon.png" width="128" height="128" alt="Disk Health app icon">
</p>

<h1 align="center">Disk Health</h1>

<p align="center">Checks the drives in and around your Mac and tells you, in plain words, how healthy they are and when one is starting to fail.</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/screenshot-dark.png">
    <img src="docs/screenshot-light.png" width="760" alt="Disk Health with sample drives in the sidebar and a degraded SATA SSD's health report on the right">
  </picture>
</p>

## Features

- **Every kind of drive:** your Mac's built-in SSD, external SSDs and hard drives, USB drives and SD cards
- **A clear verdict** for each drive: Excellent, Good, Needs Attention, Degraded, Pre-Fail or Failed, with a health percentage
- **Advice you can act on** for every problem it finds, such as backing up now or planning a replacement
- **Remaining life:** about how long the drive will last, based on how fast it's wearing out
- **The drive's own health report** (S.M.A.R.T.) in full, and its built-in self-tests
- **Surface test** that reads the whole drive to find spots that are unreadable or slow, without changing anything on it
- **History** of temperature and wear, so a slow decline is noticed early
- **Notifications** when a drive's health gets worse
- **PDF reports** for one drive or all of them
- **Updates itself** when a new version comes out
- In English, Spanish, French, German, Italian, Portuguese, Japanese, Korean and Chinese

## Install

1. Download the latest **Disk-Health-x.y.z.dmg** from [Releases](https://github.com/advandz/disk-health-app/releases).
2. Open it and drag **Disk Health** onto **Applications**.
3. Open **Disk Health** from your Applications folder. If macOS won't open it, see [macOS Gatekeeper](#macos-gatekeeper) below.
4. macOS asks whether Disk Health may send you notifications. Click **Allow** to hear about it when a drive's health gets worse.

You need macOS 26 Tahoe or later, on an Apple silicon or Intel Mac.

## macOS Gatekeeper

Disk Health isn't notarized by Apple, so macOS may stop it the first time you open it, with a message such as:

- “Disk Health” is damaged and can't be opened. You should move it to the Trash.
- “Disk Health” can't be opened because Apple cannot check it for malicious software.
- “Disk Health” is not safe to open.

The download isn't damaged. macOS shows this for apps from the internet that Apple hasn't checked.

**To open it**

1. When macOS blocks the app, click **Done** (not **Move to Trash**).
2. Open **System Settings → Privacy & Security** and scroll down to **Security**.
3. Next to the message about Disk Health, click **Open Anyway**, then enter your password or use Touch ID.

**If it says the app is damaged**

That message has no **Open Anyway** button. Open the **Terminal** app (in Applications → Utilities), paste this line, press Return, then open Disk Health again:

```bash
xattr -dr com.apple.quarantine "/Applications/Disk Health.app"
```

Only do this for a copy you downloaded from this page's [Releases](https://github.com/advandz/disk-health-app/releases).

## Use

- **Check a drive:** click it in the sidebar. The top shows its status, health and remaining life; below that are the problems found, each with what to do about it.
- **Refresh:** click **Refresh** in the toolbar or press ⌘R. Disk Health also checks your drives on its own every few minutes.
- **Run a surface test:** in **Surface Read Test**, click **Quick Scan** (about a minute) or **Extended Scan** (several minutes). macOS asks for an administrator password, because only administrators can read a whole disk. Disk Health only reads it and never changes anything.
- **Run the drive's self-test:** in **S.M.A.R.T. Attributes**, choose **Run Self-Test**. Only SATA drives offer one.
- **Save a report:** choose **File → Export Report as PDF…** (⌘E), or **Export Report for All Drives as PDF…** (⌥⌘E) for every drive.
- **Try it out:** choose **View → Show Sample Drives** (⇧⌘D) to add made-up drives in every state, from Excellent to Failed.
- **Settings:** choose **Disk Health → Settings…** (⌘,) to change how often drives are checked, notifications, the temperature unit and updates.
- **Updates:** Disk Health tells you when a new version is available. You can also choose **Disk Health → Check for Updates…**.

Want to build it yourself or contribute? See [DEVELOPER.md](DEVELOPER.md).

## License

Copyright © 2026 Advandz Technologies, LLC. Released under the [MIT License](LICENSE).
