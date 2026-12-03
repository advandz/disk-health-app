//
//  UpdaterTests.swift
//  Disk Health
//
//  Copyright © 2026 Advandz Technologies, LLC.
//

import CryptoKit
import XCTest
@testable import DiskHealthCore

/// Checks the updater's security gates: signature verification, trusted download hosts, the test-feed
/// override and the daily schedule.
final class UpdaterTests: XCTestCase {
    private let key = Curve25519.Signing.PrivateKey()
    private var publicKey: String { key.publicKey.rawRepresentation.base64EncodedString() }
    private var file: URL!

    override func setUpWithError() throws {
        file = FileManager.default.temporaryDirectory.appendingPathComponent("sigtest-\(UUID().uuidString).dmg")
        try Data((0..<100_000).map { UInt8($0 % 251) }).write(to: file)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: file)
    }

    /// Hex SHA-256 of a file, as `UpdateSigning.message` expects.
    private func hash(_ url: URL) throws -> String {
        SHA256.hash(data: try Data(contentsOf: url)).map { String(format: "%02x", $0) }.joined()
    }

    /// A base64 signature of `url` for `version`, made with `signer` (the test key by default).
    private func signature(of url: URL, version: String, by signer: Curve25519.Signing.PrivateKey? = nil) throws -> String {
        let message = UpdateSigning.message(version: version, sha256: try hash(url))
        return try (signer ?? key).signature(for: message).base64EncodedString()
    }

    // MARK: Signatures

    func testGenuineImageIsAccepted() throws {
        let sig = try signature(of: file, version: "1.2.0")
        XCTAssertTrue(UpdateSigning.verify(file: file, version: "1.2.0", signature: sig + "\n", publicKey: publicKey))
    }

    /// An old signed image served as a newer release must fail: the version is part of what's signed.
    func testReplayedImageIsRejected() throws {
        let sig = try signature(of: file, version: "1.2.0")
        XCTAssertFalse(UpdateSigning.verify(file: file, version: "1.2.1", signature: sig, publicKey: publicKey))
        XCTAssertFalse(UpdateSigning.verify(file: file, version: "1.2", signature: sig, publicKey: publicKey))
    }

    func testTamperedImageIsRejected() throws {
        let sig = try signature(of: file, version: "1.2.0")
        var bytes = try Data(contentsOf: file)
        bytes[50_000] ^= 0x01
        try bytes.write(to: file)
        XCTAssertFalse(UpdateSigning.verify(file: file, version: "1.2.0", signature: sig, publicKey: publicKey))
        try (bytes + Data([0])).write(to: file)
        XCTAssertFalse(UpdateSigning.verify(file: file, version: "1.2.0", signature: sig, publicKey: publicKey),
                       "Appended bytes")
    }

    func testSignatureFromAnotherKeyIsRejected() throws {
        let sig = try signature(of: file, version: "1.2.0", by: Curve25519.Signing.PrivateKey())
        XCTAssertFalse(UpdateSigning.verify(file: file, version: "1.2.0", signature: sig, publicKey: publicKey))
        // The test key isn't the app's real key, so the built-in public key must reject this signature too.
        let genuine = try signature(of: file, version: "1.2.0")
        XCTAssertFalse(UpdateSigning.verify(file: file, version: "1.2.0", signature: genuine))
    }

    func testMalformedSignaturesAreRejected() throws {
        let genuine = try signature(of: file, version: "1.2.0")
        XCTAssertFalse(UpdateSigning.verify(file: file, version: "1.2.0", signature: "", publicKey: publicKey))
        XCTAssertFalse(UpdateSigning.verify(file: file, version: "1.2.0", signature: "not base64!!", publicKey: publicKey))
        XCTAssertFalse(UpdateSigning.verify(file: file, version: "1.2.0",
                                            signature: Data(repeating: 7, count: 32).base64EncodedString(),
                                            publicKey: publicKey), "Wrong length")
        XCTAssertFalse(UpdateSigning.verify(file: file, version: "1.2.0",
                                            signature: genuine + String(repeating: " ", count: 2048),
                                            publicKey: publicKey), "Oversized")
        XCTAssertFalse(UpdateSigning.verify(file: file, version: "1.2.0", signature: genuine, publicKey: "not a key"))
        let missing = file.appendingPathExtension("missing")
        XCTAssertFalse(UpdateSigning.verify(file: missing, version: "1.2.0", signature: genuine, publicKey: publicKey))
    }

    func testBuiltInPublicKeyIsValid() {
        let data = Data(base64Encoded: UpdateSigning.publicKey)
        XCTAssertNotNil(data.flatMap { try? Curve25519.Signing.PublicKey(rawRepresentation: $0) })
    }

    // MARK: Feed

    func testOnlyGitHubDownloadsAreTrusted() {
        let release = URL(string: "https://github.com/advandz/disk-health-app/releases/download/v1.1.0/x.dmg")!
        XCTAssertTrue(UpdateFeed.isTrusted(release))
        XCTAssertTrue(UpdateFeed.isTrusted(URL(string: "https://objects.githubusercontent.com/x.dmg")!))
        XCTAssertFalse(UpdateFeed.isTrusted(URL(string: "http://github.com/x.dmg")!))
        XCTAssertFalse(UpdateFeed.isTrusted(URL(string: "https://github.com.evil.example/x.dmg")!))
        XCTAssertFalse(UpdateFeed.isTrusted(URL(string: "https://example.com/x.dmg")!))
        // Plain HTTP to this Mac is allowed only when testing with a feed override.
        XCTAssertFalse(UpdateFeed.isTrusted(URL(string: "http://localhost:8000/x.dmg")!))
        XCTAssertTrue(UpdateFeed.isTrusted(URL(string: "http://localhost:8000/x.dmg")!, testing: true))
        XCTAssertFalse(UpdateFeed.isTrusted(URL(string: "http://example.com/x.dmg")!, testing: true))
    }

    func testFeedOverrideComesOnlyFromALocalEnvironmentValue() {
        let key = UpdateFeed.environmentKey
        XCTAssertNil(UpdateFeed.override(in: [:]))
        XCTAssertEqual(UpdateFeed.override(in: [key: "http://127.0.0.1:8765"])?.absoluteString, "http://127.0.0.1:8765")
        XCTAssertNil(UpdateFeed.override(in: [key: "https://evil.example/repos/x"]), "Only this Mac")
        XCTAssertNil(UpdateFeed.override(in: [key: "not a url"]))
    }

    // MARK: Schedule

    func testChecksOncePerDay() {
        let now = Date()
        XCTAssertTrue(UpdateSchedule.isDue(lastCheck: nil, now: now), "Never checked")
        XCTAssertFalse(UpdateSchedule.isDue(lastCheck: now.addingTimeInterval(-3600), now: now))
        XCTAssertFalse(UpdateSchedule.isDue(lastCheck: now.addingTimeInterval(-(24 * 3600 - 60)), now: now))
        XCTAssertTrue(UpdateSchedule.isDue(lastCheck: now.addingTimeInterval(-24 * 3600), now: now))
        XCTAssertTrue(UpdateSchedule.isDue(lastCheck: now.addingTimeInterval(-3 * 24 * 3600), now: now))
        XCTAssertTrue(UpdateSchedule.isDue(lastCheck: now.addingTimeInterval(3600), now: now),
                      "A last check in the future (clock set back) must not block checks")
    }
}
