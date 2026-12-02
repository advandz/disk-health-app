# Features

Disk Health reads each drive's own health data, keeps a local history of it, and grades the result so a failing drive stands out before it fails.

## What it monitors

| Source | Drives | Indicators |
|:--|:--|:--|
| **NVMe Health Log** (log page 02h, via Apple's `NVMeSMARTLib`) | Internal Apple SSDs, T2 Macs, Thunderbolt/PCIe NVMe | Critical-warning bits (spare, temperature, reliability, read-only, backup), percentage used (wear), available spare vs threshold, media & data-integrity errors, error-log entries, unsafe shutdowns, power cycles/hours, data read/written, time above warning/critical temperature, thermal throttling |
| **ATA S.M.A.R.T.** (via `ATASMARTLib`) | Internal SATA SSD/HDD; USB drives too if a SAT SMART driver is installed | Every attribute's normalized value vs threshold (pre-fail vs old-age), overall self-assessment, reallocated / pending / offline-uncorrectable sectors, reported uncorrectable errors, command timeouts, spin retries, end-to-end errors, CRC (cable) errors, NAND program/erase failures, SSD wear indicators (177/202/231/233/169…), load cycles, power-on age, self-test result, ATA error log count, SATA link speed |
| **I/O counters** (`IOBlockStorageDriver` statistics) | **All drives**, including USB sticks and SD cards | Read/write errors and retries since connected, average response time |
| **Surface read test** (optional, read-only) | All drives | Unreadable regions, very slow (weak) regions, latency distribution, throughput |
| **History** (stored locally) | All drives | Growth of defects over time, wear rate, observed daily usage, temperature chart |

## How results are graded

- **Health %** starts from the drive's own wear indicator on SSDs, or 100 on HDDs. Each defect counter then applies a penalty, and serious findings cap the score, so a failing indicator never sits next to a high percentage.
- **Pre-Fail** needs an explicit critical indicator: 5 or more pending sectors or any growth in them, growing reallocated sectors or media errors, NVMe "reliability degraded" or "spare below threshold", unreadable regions in the surface test, or a failed self-test.
- **Failed** means the drive reports failure: its S.M.A.R.T. self-assessment failed, a pre-fail attribute crossed its threshold, or it went read-only.
- **Remaining life** for SSDs uses the wear rate measured over time once there's enough history, and before that, wear per power-on hour × daily usage (observed, or an assumed 8 h a day). For HDDs it uses power-on age against a typical service life, scaled by health, and is labeled low confidence. Drives without health data show "Not available" rather than a made-up number.
- **Confidence** shows how much data a report is based on: full S.M.A.R.T. gives high confidence, I/O counters alone give low confidence.

## Reports and sample drives

- **Export a drive's report:** **File → Export Report as PDF…** (⌘E) or the toolbar's export button.
- **Export every drive:** **File → Export Report for All Drives as PDF…** (⌥⌘E). Each drive starts on a new page.
- **Sample drives:** **View → Show Sample Drives** (⇧⌘D) adds simulated drives in every health state. They're built from raw S.M.A.R.T. data, so they go through the same analysis as real drives.

A report has the drive's status, health and findings, remaining life, disk usage, temperature history, the last surface scan, the S.M.A.R.T. attributes or NVMe log, I/O statistics and device details. It uses your default paper size (A4 or US Letter), and its text is selectable.

## Settings and updates

Open **Disk Health → Settings…** (⌘,) or the toolbar's Options menu.

Disk Health checks this repository's releases every time it starts, then once a day while it keeps running, and whenever you choose **Disk Health → Check for Updates…**. A check that fails, for example while offline, is retried an hour later. When there's a newer version it shows the release notes and offers **Install Update**, **Later** or **Skip This Version**. Installing downloads the release's DMG, checks that it's signed with the publisher's key, checks the app inside (bundle ID, version and code signature), swaps it in place and restarts. Automatic checks can be turned off in **Settings → Updates**.

## Command line

Write a PDF report from a script. The app opens, saves the report after the first drive scan, and quits, even if nothing matched. The report covers every drive, or those whose name or ID matches `-ExportReportDrive`. `-n` starts a new copy even if Disk Health is already open, and `-W` waits until it's done:

```bash
open -n -W "/Applications/Disk Health.app" --args -ExportReportPDF ~/Desktop/disk-report.pdf
open -n -W "/Applications/Disk Health.app" --args -ExportReportPDF ~/Desktop/ssd.pdf -ExportReportDrive "APPLE SSD"
```

`--demo` opens the window with only the sample drives, as in the README's screenshot, and saves no history. Add `--light` or `--dark` to pick the appearance, and `-DemoDrive "<name>"` to pick the selected drive:

```bash
open "/Applications/Disk Health.app" --args --demo --dark
```

To try another language once:

```bash
open "/Applications/Disk Health.app" --args -AppleLanguages '(de)'
```
