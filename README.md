# Teili

Split bills with friends and family, Splitwise-style, without servers.
A group lives only on its members' phones and syncs peer-to-peer. Once every
member deletes it, it is gone.

[![Latest release](https://img.shields.io/github/v/release/TrepnickKev/Teili?label=latest&color=26a69a)](https://github.com/TrepnickKev/Teili/releases/latest)

## Install

Grab the latest APK from
**[Releases](https://github.com/TrepnickKev/Teili/releases/latest)**.

| File | For |
|---|---|
| `Teili-v*.*.*-arm64-v8a.apk` | Modern phones (most users) |
| `Teili-v*.*.*-armeabi-v7a.apk` | Older 32-bit Android phones |
| `Teili-v*.*.*-x86_64.apk` | Emulators / Chromebooks |

1. On your phone, enable "Install unknown apps" for your file manager or
   browser
2. Tap the APK → **Install**

The F-Droid build is reproducible. F-Droid rebuilds each release from source
and ships it with the same signature as the GitHub APKs, so the two can update
each other. Google Play installs are signed by Google. To switch between Play
and the others, move your identity with the move code, uninstall, install the
other one and restore.

Requires **Android 7.0** (API 24) or newer.

## How it works

- **Identity:** an Ed25519 keypair per phone (`lib/core/identity.dart`). The
  public key is the member id and seeds the avatar, drawn with the same
  `animal_avatar` generator as EmberSpark (`lib/ui/avatar.dart`). At first
  setup the key can be rolled again until the avatar fits.
- **Moving to a new phone** (`lib/core/identity_move.dart`): tapping your avatar
  → Your identity shows a code with the key, the name and the group keys, sealed
  with XChaCha20-Poly1305 under a PBKDF2-SHA256 key from a passphrase. The
  passphrase is optional. Without one, the code alone is enough, and the app
  warns to show it only to the new phone. The new phone restores it at first
  start, and the groups fill in again from the other members and the relays.
- **Group = signed event log** (`lib/core/events.dart`,
  `lib/core/group_replica.dart`). Events are immutable and signed, and merging is a
  set union, so replicas converge in any sync order. State is a deterministic
  fold (`lib/core/group_state.dart`).
- **Splitting** in integer minor units, equally, by exact amounts, by shares or by percentage, with
  deterministic rounding and settle-up suggestions (`lib/core/split.dart`).
- **Invites** are QR codes carrying the group id and 256-bit group key
  (`lib/core/invite.dart`).
- **Managed members** are people without the app, such as kids or
  grandparents. They get a random id instead of a key, and only their
  guardians, members of the group, may change them. A guardian's hand-over
  code is an invite with a one-time token, whose hash is in the log. The
  person scans it, joins with their own key, and every bill of the managed
  member moves to them.
- **Categories** are per group (`categoryCreated`, `categoryRenamed`), and
  bills point at one by id, so a rename reaches every bill. Categories whose
  names differ only in case or spaces count as one, the oldest standing for
  all, so two phones adding "Food" at once end up with one. Renaming to an
  existing name merges the two.
- **Sync** exchanges version vectors and missing events, encrypted with the
  group key (`lib/sync/sync_session.dart`), over any `FrameChannel`.
  It runs over TCP on the local network (`lib/sync/lan_sync.dart`).
  Phones on the same Wi-Fi find each other via mDNS (`_teili._tcp`,
  `lib/sync/lan_discovery.dart`). The announcement holds only a random name
  and the port.
  Each group's sync mode is either "Nostr Relay" (default for new groups) or
  "Wi-Fi only". Nostr relays (`lib/sync/nostr_sync.dart`) only see ciphertext
  under a key-derived topic, with a 90-day NIP-40 expiry.
- **Settle up with Lightning** (optional, `lib/core/lightning.dart`): a
  member can set a Lightning address (name@domain) or an LNURL-pay under
  their avatar → Your identity, by typing, pasting or scanning it, and it is shared with their
  groups. An LNURL is checked once when saved and must be a pay request.
  If its wallet names a Lightning address that leads to the same place,
  that address is stored instead because it reads better. Whoever owes them money gets a "Pay with Lightning" button
  under To settle up. Teili converts the amount to sats at the current
  rate, asks the recipient's wallet for an invoice (LNURL-pay) and hands
  it to any installed Lightning wallet. If that fails, the wallet gets the
  bare address or LNURL. After "Yes, paid" the payment is recorded as a settlement
  for everyone. Only two hosts are asked, and only when you tap the button,
  mempool.space for the exchange rate and the recipient's wallet domain.
  Members without a Lightning address see no change.
- **Notifications** while the app is closed (Android, opt-in in Settings,
  `lib/background/`). Relays cannot push and there is no Teili server, so
  WorkManager runs a check about every 15 minutes. It fetches new entries
  from the relays, shows a notification for changes by other members and
  saves nothing. Groups set to Wi-Fi only are not checked.
  While the app is open, each group syncs every 30 seconds, when the app comes
  back to the foreground and right after a change. It syncs with members'
  phones it has met before, with Teili phones found on the Wi-Fi and with
  the relays if enabled. An encrypted sync file is planned.

## F-Droid compatibility

Teili uses no proprietary Google components (no Play Services, Firebase,
ML Kit or ads), so it can be built for F-Droid. `test/fdroid_deps_test.dart`
fails if a Dart dependency brings one in.

The plugins pull in these native Android libraries, all open source.

| Plugin | Android library | License |
| --- | --- | --- |
| flutter_zxing (QR scanning, zxing-cpp) | AndroidX CameraX, Guava | Apache-2.0 |
| flutter_secure_storage | Google Tink | Apache-2.0 |
| image_picker (via flutter_zxing) | AndroidX | Apache-2.0 |
| bonsoir (Wi-Fi discovery) | none, uses Android's NsdManager | MIT |
| workmanager (background check) | AndroidX WorkManager | Apache-2.0 |
| flutter_local_notifications | AndroidX Core, Gson | Apache-2.0 |
| package_info_plus (About) | none | BSD-3-Clause |
| url_launcher (donation link) | AndroidX Core, Browser | Apache-2.0 |
| path_provider | none (JNI) | BSD-3-Clause |

QR scanning uses zxing-cpp, because the more common `mobile_scanner` needs
ML Kit.

The release build also leaves out the Google-encrypted dependency list AGP
adds to APKs (F-Droid rejects it, the Play bundle keeps it), links the
plugins' native libraries without a build ID, and strips the audio, storage
and foreground-service permissions the plugins pull in but Teili never uses.

## Develop

Requires Flutter >= 3.50 (same as EmberSpark). Release builds use the exact
version in `FLUTTER_VERSION` of `.github/workflows/build.yml`.

```sh
tool/fetch_tesseract4android.sh
flutter pub get
flutter analyze
flutter test
flutter run
```

The first line fetches the source of Tesseract4Android 4.9.0 into
`.tesseract4android`. "Scan receipt" reads receipts with it on the phone,
and the Android build compiles its native code (Tesseract, Leptonica,
libjpeg and libpng) from source with the app's NDK. The language data in
`assets/tessdata` is described in its README.

To build APKs to sideload, run this.

```sh
flutter build apk --release --split-per-abi
```

Release signing needs an `android/key.properties` with your own keystore
(`storeFile`, `storePassword`, `keyAlias`, `keyPassword`, with `storeFile`
relative to `android/app`). Without it, release builds are signed with the
debug key. `TEILI_UNSIGNED_RELEASE=1` builds an unsigned APK, which is what
F-Droid does. Official releases are built by the `Build & publish` GitHub
workflow, which signs with the keystore from the repository secrets, uploads
the AAB to Google Play and attaches the APKs to a GitHub release. The secrets
it needs, and the steps on Google Play and F-Droid, are in
[STORE_CHECKLIST.md](STORE_CHECKLIST.md).

### Releasing

1. Bump `version:` in `pubspec.yaml`, e.g. `0.1.0+2` to `0.1.1+3`. The part
   after `+` is the Android version code and must only ever grow, also past
   any AAB uploaded to Google Play by hand. The App Bundle uses it as is, and
   split APKs get code * 10 + 1 (armeabi-v7a), 2 (arm64-v8a) or 3 (x86_64).
   Play only ever sees the AAB codes and GitHub and F-Droid only the APK
   codes, so the two never meet.
2. Add `fastlane/metadata/android/<locale>/changelogs/<code>.txt` in `en-US`
   and `de-DE` for the three APK codes, e.g. `31.txt`, `32.txt`, `33.txt`.
3. Commit on `main`, then run the `Build & publish` workflow on `main` with
   "Publish" ticked (unticked, it is a test run that only keeps the signed
   APKs and the AAB as workflow artifacts). It
   reads the version from `pubspec.yaml`, fails if the tag already exists, and
   creates the tag `v<version>`. F-Droid picks up new tags, rebuilds that
   commit and checks that its APKs match the ones on the GitHub release.
4. When updating Flutter, change `FLUTTER_VERSION` in the workflow and the
   `flutter@` srclib of the F-Droid recipe together.

## Support

Teili is built and maintained in spare time. If it makes splitting bills
with friends easier, the Lightning and Bitcoin donation addresses are shown
inside the app at **Settings → About**. Every bit keeps the project alive.
Thank you.

- Lightning: `LNURL1DP68GURN8GHJ7MRWVF5HGUEWW3EX2URWD93KKTNYV5HKCMN4WFK8QT63FPG4XJ65L3U6W3`
- Bitcoin: `bc1qcvm7vc3cqt3dazjj9pqvxdg0pxuxf3jtdaf5la`
