# Signed updates — changes for La Cue (Updater.swift)

Goal: La Cue installs an update **only** if `version.json` carries a valid Ed25519
signature made with Marco's private key. A hacked website, GitHub account or domain
can then no longer push a fake build.

## 1. Add the file

Copy `UpdateSignature.swift` into `Sources/LaCue/` and paste the public key
(from `swift lacue_sign.swift keygen`) into `publicKeyBase64`.

## 2. `UpdateInfo` — one new field

```swift
struct UpdateInfo: Codable, Equatable {
    var build: Int
    var version: String?
    var url: URL
    var sha256: String?
    var size: Int64?
    var notes: String?
    var minimumSystem: String?
    var ping: String?
    /// Ed25519 signature (base64) of "LaCue|<build>|<sha256>" — see UpdateSignature.swift
    var signature: String?
}
```

## 3. `check(engine:force:)` — refuse unsigned builds

Right after `guard info.build > self.currentBuild else { … }` and **before**
`self.sendPing(info.ping)` / `self.available = info`:

```swift
guard UpdateSignature.isValid(info) else {
    if force { self.phase = .failed("This update isn't signed by La Cue — ignored") }
    return
}
```

## 4. `prepare(dmg:sha256:)` — checksum and signature are now mandatory

Replace the optional checksum check with:

```swift
guard let a = available, UpdateSignature.isValid(a),
      let sha256, !sha256.isEmpty, sha256 == a.sha256?.lowercased() else {
    return .failure(Msg(text: "The update isn't signed by La Cue"))
}
guard let h = Self.sha256(of: dmg), h == sha256 else {
    return .failure(Msg(text: "The download is damaged (checksum)"))
}
```

(the existing hdiutil / teamID steps stay as they are)

## 5. `sendPing(_:)` — only to GoatCounter

```swift
guard let url = URL(string: s), url.scheme == "https",
      url.host?.hasSuffix(".goatcounter.com") == true else { return }
```

## Notes

- Builds that already exist (89, 90) don't check signatures: they will update once
  to the first signed build, and from then on every update is verified.
- From the first signed build on, every `version.json` **must** contain `signature`,
  otherwise installed copies simply ignore the update (safe failure).
- Keep a backup of the private key (`swift lacue_sign.swift export`) in a password
  manager. If the key is lost, signed copies can't be updated anymore.
