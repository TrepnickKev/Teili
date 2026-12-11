# Tabkin

Split bills with friends and family, Splitwise-style, without servers.
A group lives only on its members' phones and syncs peer-to-peer. Once every
member deletes it, it is gone.

## How it works

- **Identity:** an Ed25519 keypair per phone (`lib/core/identity.dart`). The
  public key is the member id and seeds the avatar, drawn with the same
  `animal_avatar` generator as EmberSpark (`lib/ui/avatar.dart`). At first
  setup the key can be rolled again until the avatar fits.
- **Moving to a new phone** (`lib/core/identity_move.dart`): Settings → Your
  identity shows a code with the key, the name and the group keys, sealed
  with XChaCha20-Poly1305 under a PBKDF2-SHA256 key from a passphrase. The
  passphrase is optional: without one the code alone is enough, and the app
  warns to show it only to the new phone. The new phone restores it at first
  start, and the groups fill in again from the other members and the relays.
- **Group = signed event log** (`lib/core/events.dart`,
  `lib/core/group_replica.dart`). Events are immutable and signed, and merging is a
  set union, so replicas converge in any sync order. State is a deterministic
  fold (`lib/core/group_state.dart`).
- **Splitting** in integer minor units, equally or by percentage, with
  deterministic rounding and settle-up suggestions (`lib/core/split.dart`).
- **Invites** are QR codes carrying the group id and 256-bit group key
  (`lib/core/invite.dart`).
- **Sync** exchanges version vectors and missing events, encrypted with the
  group key (`lib/sync/sync_session.dart`), over any `FrameChannel`.
  Implemented: TCP on the local network (`lib/sync/lan_sync.dart`).
  Phones on the same Wi-Fi find each other via mDNS (`_tabkin._tcp`,
  `lib/sync/lan_discovery.dart`). The announcement holds only a random name
  and the port.
  Each group's sync mode is either "Nostr Relay" (default for new groups) or
  "WLAN Only". Nostr relays (`lib/sync/nostr_sync.dart`) only see ciphertext
  under a key-derived topic, with a 90-day NIP-40 expiry.
- **Settle up with Lightning** (optional, `lib/core/lightning.dart`): a
  member can set a Lightning address (name@domain) or an LNURL-pay in
  Settings, by typing, pasting or scanning it, and it is shared with their
  groups. An LNURL is checked once when saved and must be a pay request;
  if its wallet names a Lightning address that leads to the same place,
  that address is stored instead because it reads better. Whoever owes them money gets a "Pay with Lightning" button
  under To settle up. Tabkin converts the amount to sats at the current
  rate, asks the recipient's wallet for an invoice (LNURL-pay) and hands
  it to any installed Lightning wallet; if that fails, the wallet gets the
  bare address or LNURL. After "Yes, paid" the payment is recorded as a settlement
  for everyone. Only two hosts are asked, and only when you tap the button:
  mempool.space for the exchange rate and the recipient's wallet domain.
  Members without a Lightning address see no change.
- **Notifications** while the app is closed (Android, opt-in in Settings,
  `lib/background/`). Relays cannot push and there is no Tabkin server, so
  WorkManager runs a check about every 15 minutes: it fetches new entries
  from the relays, shows a notification for changes by other members and
  saves nothing. Groups set to WLAN Only are not checked.
  While the app is open, each group syncs every 30 seconds, when the app comes
  back to the foreground and right after a change. It syncs with members'
  phones it has met before, with Tabkin phones found on the Wi-Fi and with
  the relays if enabled. Planned: encrypted sync file.

## F-Droid compatibility

Tabkin uses no proprietary Google components (no Play Services, Firebase,
ML Kit or ads), so it can be built for F-Droid. `test/fdroid_deps_test.dart`
fails if a Dart dependency brings one in.

Native Android libraries pulled in by plugins, all open source:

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

## Develop

Requires Flutter >= 3.50 (same as EmberSpark).

```sh
flutter pub get
flutter analyze
flutter test
flutter run
```

## Support

Tabkin is built and maintained in spare time. If it makes splitting bills
with friends easier, the Lightning and Bitcoin donation addresses are shown
inside the app at **Settings → About**. Every bit keeps the project alive.
Thank you.

- Lightning: `LNURL1DP68GURN8GHJ7MRWVF5HGUEWW3EX2URWD93KKTNYV5HKCMN4WFK8QT63FPG4XJ65L3U6W3`
- Bitcoin: `bc1qcvm7vc3cqt3dazjj9pqvxdg0pxuxf3jtdaf5la`
