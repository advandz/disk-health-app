//
//  UpdateSigning.swift
//  Disk Health
//
//  Copyright © 2026 Advandz Technologies, LLC.
//

import CryptoKit
import Foundation

/// Update disk images are signed with a private key kept off GitHub (see Scripts/sign-update.swift).
/// The app only installs an image whose signature matches this public key, so someone who controls
/// the download (a hijacked release, a proxy) can't make Disk Health install their own app.
public enum UpdateSigning {
    /// Ed25519 public key, base64. build-app.sh reads it from this line to check each new signature.
    public static let publicKey = "tUoX1JHmJqcB3GGcgxLj5ia1PqV+rMQNQlRRVejIqdw="

    /// A signature file is one base64 line of about 90 bytes; anything much larger isn't one.
    public static let maximumSignatureSize = 1024

    /// What gets signed: the version is included, so an old signed image can't pass as a new release.
    public static func message(version: String, sha256: String) -> Data {
        Data("disk-health-update\n\(version)\n\(sha256)\n".utf8)
    }

    /// True when `signature` (base64 text) is a valid signature of this file and version.
    public static func verify(
        file: URL, version: String, signature: String, publicKey: String = UpdateSigning.publicKey
    ) -> Bool {
        guard signature.utf8.count <= maximumSignatureSize,
              let keyData = Data(base64Encoded: publicKey),
              let key = try? Curve25519.Signing.PublicKey(rawRepresentation: keyData),
              let sig = Data(base64Encoded: signature.trimmingCharacters(in: .whitespacesAndNewlines)),
              sig.count == 64,
              let handle = try? FileHandle(forReadingFrom: file)
        else { return false }
        defer { try? handle.close() }
        var hasher = SHA256()
        // Hash in 1 MB chunks so a large disk image isn't loaded into memory at once.
        while let chunk = try? handle.read(upToCount: 1 << 20), !chunk.isEmpty { hasher.update(data: chunk) }
        let hash = hasher.finalize().map { String(format: "%02x", $0) }.joined()
        return key.isValidSignature(sig, for: message(version: version, sha256: hash))
    }
}
