# Tabkin

Split bills with friends and family, Splitwise-style, without servers.
A group lives only on its members' phones and syncs peer-to-peer; once every
member deletes it, it is gone.

## How it works

- **Identity:** an Ed25519 keypair per phone (`lib/core/identity.dart`). The
  public key is the member id and seeds the avatar, drawn with the same
  `animal_avatar` generator as EmberSpark (`lib/ui/avatar.dart`).
- **Group = signed event log** (`lib/core/events.dart`,
  `lib/core/group_replica.dart`). Events are immutable and signed; merging is a
  set union, so replicas converge in any sync order. State is a deterministic
  fold (`lib/core/group_state.dart`).
- **Splitting** in integer minor units with deterministic rounding and
  settle-up suggestions (`lib/core/split.dart`).
- **Invites** are QR codes carrying the group id and 256-bit group key
  (`lib/core/invite.dart`).
- **Sync** exchanges version vectors and missing events, encrypted with the
  group key (`lib/sync/sync_session.dart`), over any `FrameChannel`.
  Implemented: TCP on the local network (`lib/sync/lan_sync.dart`).
  Opt-in per group: Nostr relays (`lib/sync/nostr_sync.dart`); relays only
  see ciphertext under a key-derived topic, with a 90-day NIP-40 expiry.
  Planned: mDNS discovery, encrypted sync file.

## F-Droid compatibility

Tabkin uses no proprietary Google components (no Play Services, Firebase,
ML Kit or ads), so it can be built for F-Droid. `test/fdroid_deps_test.dart`
fails if one sneaks into the Dart dependencies.

Native Android libraries pulled in by plugins, all open source:

| Plugin | Android library | License |
| --- | --- | --- |
| flutter_zxing (QR scanning, zxing-cpp) | AndroidX CameraX, Guava | Apache-2.0 |
| flutter_secure_storage | Google Tink | Apache-2.0 |
| image_picker (via flutter_zxing) | AndroidX | Apache-2.0 |
| path_provider | none (JNI) | BSD-3-Clause |

QR scanning deliberately uses zxing-cpp instead of `mobile_scanner`, which
relies on ML Kit.

## Develop

Requires Flutter >= 3.50 (same as EmberSpark).

```sh
flutter pub get
flutter analyze
flutter test
flutter run
```
