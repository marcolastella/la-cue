#!/usr/bin/env swift
// La Cue — update signing (Ed25519)
//
// The private key lives only in the login Keychain of Marco's Mac.
// La Cue contains only the public key and installs an update only if its signature is valid.
//
//   swift lacue_sign.swift keygen              → create the key (once) and print the PUBLIC key
//   swift lacue_sign.swift pubkey              → print the public key again
//   swift lacue_sign.swift sign LaCue-91.dmg 91 → sign a build, writes LaCue-91.dmg.sig.json
//   swift lacue_sign.swift export              → print the PRIVATE key for a safe backup (password manager)
//   swift lacue_sign.swift import <base64>     → restore the private key from a backup on a new Mac
//
// Signed message:  "LaCue|<build>|<sha256 of the DMG, lowercase hex>"

import Foundation
import CryptoKit
import Security

let service = "La Cue update signing key"
let account = "lacue"

func fail(_ s: String) -> Never { FileHandle.standardError.write(Data("✗ \(s)\n".utf8)); exit(1) }

func loadKey() -> Curve25519.Signing.PrivateKey? {
    let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                            kSecAttrService as String: service,
                            kSecAttrAccount as String: account,
                            kSecReturnData as String: true,
                            kSecMatchLimit as String: kSecMatchLimitOne]
    var item: CFTypeRef?
    guard SecItemCopyMatching(q as CFDictionary, &item) == errSecSuccess, let d = item as? Data else { return nil }
    return try? Curve25519.Signing.PrivateKey(rawRepresentation: d)
}

func saveKey(_ k: Curve25519.Signing.PrivateKey) {
    let add: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                              kSecAttrService as String: service,
                              kSecAttrAccount as String: account,
                              kSecAttrLabel as String: service,
                              kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
                              kSecValueData as String: k.rawRepresentation]
    let st = SecItemAdd(add as CFDictionary, nil)
    guard st == errSecSuccess else { fail("Could not save the key in the Keychain (error \(st)).") }
}

func sha256Hex(_ url: URL) -> String {
    guard let h = FileHandle(forReadingAtPath: url.path) else { fail("Can't open \(url.path)") }
    var hasher = SHA256()
    while true {
        let chunk = h.readData(ofLength: 1 << 20)
        if chunk.isEmpty { break }
        hasher.update(data: chunk)
    }
    return hasher.finalize().map { String(format: "%02x", $0) }.joined()
}

let args = CommandLine.arguments
let cmd = args.count > 1 ? args[1] : ""

switch cmd {
case "keygen":
    if let k = loadKey() {
        print("A key already exists in your Keychain. Public key:\n\n\(k.publicKey.rawRepresentation.base64EncodedString())\n")
        exit(0)
    }
    let k = Curve25519.Signing.PrivateKey()
    saveKey(k)
    print("""
    ✓ New signing key saved in your Keychain ("\(service)").

    PUBLIC key (put this in UpdateSignature.swift → publicKeyBase64):

    \(k.publicKey.rawRepresentation.base64EncodedString())

    IMPORTANT: make a backup now →  swift lacue_sign.swift export
    and keep it in your password manager. Without it you can't sign updates if this Mac breaks.
    """)

case "pubkey":
    guard let k = loadKey() else { fail("No key yet. Run: swift lacue_sign.swift keygen") }
    print(k.publicKey.rawRepresentation.base64EncodedString())

case "sign":
    guard args.count >= 4, let build = Int(args[3]) else { fail("Usage: swift lacue_sign.swift sign LaCue-91.dmg 91") }
    guard let k = loadKey() else { fail("No key yet. Run: swift lacue_sign.swift keygen") }
    let url = URL(fileURLWithPath: args[2])
    guard FileManager.default.fileExists(atPath: url.path) else { fail("File not found: \(url.path)") }
    let sha = sha256Hex(url)
    let size = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int) ?? 0
    let msg = Data("LaCue|\(build)|\(sha)".utf8)
    guard let sig = try? k.signature(for: msg) else { fail("Signing failed") }
    let out: [String: Any] = ["build": build, "file": url.lastPathComponent, "sha256": sha, "size": size,
                              "signature": sig.base64EncodedString(),
                              "publicKey": k.publicKey.rawRepresentation.base64EncodedString()]
    let json = try! JSONSerialization.data(withJSONObject: out, options: [.prettyPrinted, .sortedKeys])
    let sigURL = url.deletingLastPathComponent().appendingPathComponent(url.lastPathComponent + ".sig.json")
    try! json.write(to: sigURL)
    print("✓ Signed build \(build)\n  sha256    \(sha)\n  signature \(sig.base64EncodedString())\n  → \(sigURL.path)\n\nSend the DMG together with \(sigURL.lastPathComponent).")

case "export":
    guard let k = loadKey() else { fail("No key yet.") }
    print("PRIVATE key — keep it secret (password manager only, never in a chat, email or repo):\n\n\(k.rawRepresentation.base64EncodedString())\n")

case "import":
    guard args.count >= 3, let d = Data(base64Encoded: args[2]),
          let k = try? Curve25519.Signing.PrivateKey(rawRepresentation: d) else { fail("Usage: swift lacue_sign.swift import <base64 private key>") }
    if loadKey() != nil { fail("A key already exists in this Keychain.") }
    saveKey(k)
    print("✓ Key restored. Public key: \(k.publicKey.rawRepresentation.base64EncodedString())")

default:
    print("""
    La Cue update signing
      swift lacue_sign.swift keygen
      swift lacue_sign.swift pubkey
      swift lacue_sign.swift sign <LaCue-NN.dmg> <build>
      swift lacue_sign.swift export
      swift lacue_sign.swift import <base64>
    """)
}
