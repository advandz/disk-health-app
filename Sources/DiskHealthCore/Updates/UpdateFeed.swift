//
//  UpdateFeed.swift
//  Disk Health
//
//  Copyright © 2026 Advandz Technologies, LLC.
//

import Foundation

/// Where the updater looks for releases, and which download addresses it accepts.
public enum UpdateFeed {
    /// Environment variable that points the updater at a local copy of the GitHub API, for testing:
    /// `open --env DISK_HEALTH_UPDATE_FEED=http://127.0.0.1:8765 "build/Disk Health.app"`.
    /// It's read from the environment only, never from preferences: any program running as you could
    /// write a preference and have Disk Health install its own app.
    public static let environmentKey = "DISK_HEALTH_UPDATE_FEED"

    /// The test feed from the environment, if it's set and on this Mac.
    public static func override(in environment: [String: String] = ProcessInfo.processInfo.environment) -> URL? {
        guard let value = environment[environmentKey], let url = URL(string: value), isLocal(url) else { return nil }
        return url
    }

    /// The GitHub REST API base for a repository such as "advandz/disk-health-app".
    public static func gitHubAPI(for repository: String) -> URL {
        URL(string: "https://api.github.com/repos/\(repository)")!
    }

    /// Downloads must come over HTTPS from GitHub, or, when testing with a feed override, from this Mac.
    public static func isTrusted(_ url: URL, testing: Bool = false) -> Bool {
        if testing && isLocal(url) { return true }
        let host = (url.host ?? "").lowercased()
        guard url.scheme == "https" else { return false }
        return host == "github.com" || host.hasSuffix(".github.com") || host.hasSuffix(".githubusercontent.com")
    }

    /// An http or https address on this Mac.
    static func isLocal(_ url: URL) -> Bool {
        ["http", "https"].contains(url.scheme ?? "") && ["127.0.0.1", "localhost", "::1"].contains(url.host ?? "")
    }
}

/// When the app looks for a new version on its own.
///
/// It checks every time it starts, and while it keeps running, again once a day. A check that fails
/// (offline, GitHub unreachable) doesn't count, so it's retried at the next hourly tick.
public enum UpdateSchedule {
    /// Time between automatic checks while the app runs.
    public static let interval: TimeInterval = 24 * 3600
    /// How often a running app looks at whether a check is due.
    public static let tick: TimeInterval = 3600

    /// Whether a periodic check is due, given the last successful one.
    /// A last-check date in the future (the clock was set back) counts as due.
    public static func isDue(lastCheck: Date?, now: Date = Date()) -> Bool {
        guard let lastCheck, lastCheck <= now else { return true }
        return now.timeIntervalSince(lastCheck) >= interval
    }
}
