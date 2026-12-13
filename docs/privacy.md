---
title: Teili — Privacy Policy
permalink: /privacy
---

# Teili — Privacy Policy

*Last updated: 2026-12-13*

Teili is an open-source app for splitting bills within a group of friends, family or flatmates. It is published by the Teili project on GitHub. This policy describes exactly what data Teili handles, where it goes, and what it does **not** do.

## TL;DR

- Teili **does not run a backend** and has **no accounts**. There is no email, phone number or password.
- A group lives only on its members' phones. Phones exchange it directly on the same Wi-Fi, or through public Nostr relays that only see encrypted data.
- Teili never holds or moves money. Lightning payments happen in your own wallet app.
- **No analytics, no ads, no third-party SDKs, no telemetry.**
- Auto-backup to Google Drive and device-to-device transfer are **disabled**. Moving to a new phone goes through the move code in Settings.

## Data stored on your device

| Item | Why |
|---|---|
| Your identity key (Ed25519) | Signs every entry you make, so nobody can change your bills. Stored in the Android Keystore via `flutter_secure_storage` |
| Your display name and, optionally, your Lightning address or LNURL-pay | Shown to the members of your groups |
| Your groups: name, currency, members, bills, payments and the group key | The bill split itself. Stored in the app's private storage |
| Addresses of members' phones met on the Wi-Fi, and the relays of each group | To sync again later |
| Language, notification setting and which changes you were already told about | UI preferences |

These values are deleted when you uninstall the app. A group is gone for good once every member has deleted it.

## Data sent off the device

Teili contacts only these:

1. **Other members' phones on the same Wi-Fi.** Teili announces itself on the local network via mDNS (`_teili._tcp`) with a random name and a port, and syncs groups directly with other Teili phones. Group data is encrypted with the group key; only members have it.
2. **Nostr relays** (for groups set to "Nostr Relay", the default; by default `relay.damus.io`, `nos.lol` and `relay.primal.net`). Teili publishes and fetches the group's entries there, encrypted with the group key and filed under a topic derived from it, with an expiry of 90 days. The relays see neither the group's content nor who its members are, but like any server they see your IP address. Groups set to "WLAN Only" never use relays.
3. **`mempool.space`**, only when you tap "Pay with Lightning": `GET https://mempool.space/api/v1/prices` for the current BTC exchange rate. No identifying information is sent.
4. **The recipient's Lightning wallet server**, only when you tap "Pay with Lightning": Teili asks the server behind their Lightning address or LNURL-pay for an invoice of the amount you owe. Like any server, it sees your IP address.

If you turn on notifications, Teili checks the Nostr relays of your groups in the background about every 15 minutes. It contacts nothing else for this.

Scanning a QR code happens on your device only. Nothing is uploaded. Teili does **not** contact any server operated by the Teili project itself.

## Permissions

| Android permission | Purpose |
|---|---|
| `INTERNET` | Sync with members' phones and the Nostr relays, and the Lightning requests above |
| `ACCESS_NETWORK_STATE` | Know whether a Wi-Fi is connected before syncing nearby |
| `CHANGE_WIFI_MULTICAST_STATE` | Find other members' phones on the same Wi-Fi (mDNS) |
| `CAMERA` | Scan invite, sync and move codes, and Lightning addresses |
| `POST_NOTIFICATIONS` | Optional notifications about new bills and members |
| `WAKE_LOCK`, `RECEIVE_BOOT_COMPLETED` | Let the background check finish and keep it scheduled after a restart |

The camera is marked optional, so the app still installs on devices without one.

## Auto-backup and device transfer

Teili opts **out** of Android Auto Backup to Google Drive and of device-to-device transfer (`android:allowBackup="false"` and data-extraction rules that exclude all storage). The identity key cannot be restored on another phone anyway, and a cloud copy of the group keys would leave the members' phones. To move to a new phone, use Settings → Your identity → Move to a new phone.

## Children

Teili is not directed at children under 13.

## Open source

Teili is open source. The code that handles everything described above is publicly auditable at <https://github.com/TrepnickKev/Teili>.

## Contact

Questions, complaints, or data requests: open an issue at <https://github.com/TrepnickKev/Teili/issues>.

## Changes

If this policy changes materially, the change will be reflected in the "Last updated" date above and noted in the release notes for the version that introduces the change.
