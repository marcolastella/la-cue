import Foundation
import CryptoKit

// MARK: - Signed updates (Ed25519)
//
// lacue.app/version.json carries "signature": Ed25519 over  "LaCue|<build>|<sha256>".
// The private key exists only in Marco's Keychain (tools/signing/lacue_sign.swift).
// La Cue holds only the public key below, so even someone who took over the website,
// the GitHub account or the domain could not push a fake update: without a valid
// signature the update is ignored.

enum UpdateSignature {
    /// Public key, base64 (32 bytes) — output of `swift lacue_sign.swift keygen`
    static let publicKeyBase64 = "GdZrH1pUEZ6eptP1cg3sehlHOfqtdQMThGZpKwDfOoU="

    static func message(build: Int, sha256: String) -> Data {
        Data("LaCue|\(build)|\(sha256.lowercased())".utf8)
    }

    /// true only when version.json has a sha256 and a signature made with Marco's key
    static func isValid(_ info: UpdateInfo) -> Bool {
        guard let sig = info.signature, let sigData = Data(base64Encoded: sig),
              let sha = info.sha256, sha.count == 64,
              let keyData = Data(base64Encoded: publicKeyBase64),
              let key = try? Curve25519.Signing.PublicKey(rawRepresentation: keyData) else { return false }
        return key.isValidSignature(sigData, for: message(build: info.build, sha256: sha))
    }
}
