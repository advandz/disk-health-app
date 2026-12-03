//
//  sign-update.swift
//  Disk Health
//
//  Copyright © 2026 Advandz Technologies, LLC.
//
//  Signs update disk images so the app's updater can tell a real release from a forged one.
//
//    swift Scripts/sign-update.swift keygen                     creates the private key (once) and prints the public key
//    swift Scripts/sign-update.swift public-key                 prints the public key for UpdateSigning.publicKey
//    swift Scripts/sign-update.swift sign <dmg> <version>       writes <dmg>.sig
//    swift Scripts/sign-update.swift verify <dmg> <version> <public key>
//                                                               checks <dmg>.sig the way the app will
//
//  The private key lives outside the repository (DISK_HEALTH_SIGNING_KEY, default
//  ~/.com.advandz.diskhealth/update-signing.key). Back it up and never commit it: without it, new
//  releases can't be installed automatically by existing copies of the app. The signed message must
//  match UpdateSigning.message in Sources/DiskHealthCore/Updates/UpdateSigning.swift.
//

import CryptoKit
import Foundation

let keyPath = ProcessInfo.processInfo.environment["DISK_HEALTH_SIGNING_KEY"].map { ($0 as NSString).expandingTildeInPath }
    ?? NSHomeDirectory() + "/.com.advandz.diskhealth/update-signing.key"

/// Prints `text` to stderr and exits with status 1.
func fail(_ text: String) -> Never {
    FileHandle.standardError.write(Data((text + "\n").utf8))
    exit(1)
}

/// Reads the base64 Ed25519 private key from `keyPath`, or exits with instructions.
func loadKey() -> Curve25519.Signing.PrivateKey {
    guard let text = try? String(contentsOfFile: keyPath, encoding: .utf8),
          let raw = Data(base64Encoded: text.trimmingCharacters(in: .whitespacesAndNewlines)),
          let key = try? Curve25519.Signing.PrivateKey(rawRepresentation: raw)
    else { fail("No signing key at \(keyPath). Run: swift Scripts/sign-update.swift keygen") }
    return key
}

/// What gets signed, in the same layout as UpdateSigning.message: the version is signed too, so an
/// old image can't pass as a newer release.
func message(file: String, version: String) -> Data {
    guard let data = try? Data(contentsOf: URL(fileURLWithPath: file), options: .mappedIfSafe) else {
        fail("Couldn't read \(file)")
    }
    let hash = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    return Data("disk-health-update\n\(version)\n\(hash)\n".utf8)
}

let args = Array(CommandLine.arguments.dropFirst())
switch args.first {
case "keygen":
    if FileManager.default.fileExists(atPath: keyPath) {
        print("Key already exists at \(keyPath)")
    } else {
        let directory = (keyPath as NSString).deletingLastPathComponent
        try FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
        // Owner-only permissions on both the folder and the key file, set before the key is written.
        let keyText = Curve25519.Signing.PrivateKey().rawRepresentation.base64EncodedString() + "\n"
        guard FileManager.default.createFile(atPath: keyPath, contents: Data(keyText.utf8),
                                             attributes: [.posixPermissions: 0o600]) else {
            fail("Couldn't create \(keyPath)")
        }
        print("Created \(keyPath). Back it up and keep it secret.")
    }
    print("Public key: \(loadKey().publicKey.rawRepresentation.base64EncodedString())")

case "public-key":
    print(loadKey().publicKey.rawRepresentation.base64EncodedString())

case "sign":
    guard args.count == 3 else { fail("usage: sign <dmg> <version>") }
    let signature = try loadKey().signature(for: message(file: args[1], version: args[2]))
    try Data((signature.base64EncodedString() + "\n").utf8).write(to: URL(fileURLWithPath: args[1] + ".sig"))
    print("Signed \(args[1]) (version \(args[2]))")

case "verify":
    guard args.count == 4 else { fail("usage: verify <dmg> <version> <public key>") }
    guard let text = try? String(contentsOfFile: args[1] + ".sig", encoding: .utf8),
          let signature = Data(base64Encoded: text.trimmingCharacters(in: .whitespacesAndNewlines)),
          let keyData = Data(base64Encoded: args[3]),
          let key = try? Curve25519.Signing.PublicKey(rawRepresentation: keyData)
    else { fail("Couldn't read \(args[1]).sig or the public key") }
    guard key.isValidSignature(signature, for: message(file: args[1], version: args[2])) else {
        fail("\(args[1]).sig doesn't verify for version \(args[2]) with that public key")
    }
    print("Verified \(args[1]).sig (version \(args[2]))")

default:
    fail("usage: sign-update.swift keygen | public-key | sign <dmg> <version> | verify <dmg> <version> <public key>")
}
