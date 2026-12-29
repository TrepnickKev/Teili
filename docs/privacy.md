---
title: Teili — Privacy Policy
permalink: /privacy
---

# Teili — Privacy Policy

*Last updated: 2026-12-29*

Teili is an open-source app for splitting bills within a group of friends, family or flatmates. It is published by the Teili project on GitHub. This policy describes exactly what data Teili handles, where it goes, and what it does **not** do. The German version, [Datenschutzerklärung](datenschutz), is the binding one.

## TL;DR

- Teili **does not run a backend** and has **no accounts**. There is no email, phone number or password.
- A group lives only on its members' phones. Phones exchange it directly on the same Wi-Fi, or through public Nostr relays that only see encrypted data.
- Teili never holds or moves money. Lightning payments happen in your own wallet app.
- **No analytics, no ads, no third-party SDKs, no telemetry.**
- Auto-backup to Google Drive and device-to-device transfer are **disabled**. Moving to a new phone goes through the move code or a backup file under your avatar → Your identity.

## Controller

Trepnick Solutions
Germany

Email: <teili@trepnick.de>

Almost everything below happens on your phone or between the phones of your group. We, the publisher of the app, see none of it and store no data about you.

## Data stored on your device

| Item | Why |
|---|---|
| Your identity key (Ed25519) | Signs every entry you make, so nobody can change your bills. Stored in the Android Keystore via `flutter_secure_storage` |
| Your display name and, optionally, your Lightning address or LNURL-pay | Shown to the members of your groups |
| Your groups: name, icon, colour, currency, members, bills, payments and the group key | The bill split itself. Stored in the app's private storage |
| A background picture chosen for a group | Shown at the top of the group to every member. Made smaller on the phone first, without its metadata such as where it was taken, then sent encrypted with the group key like the bills, over the Wi-Fi and the group's relays. Relays only see ciphertext. Removed for everyone when a member removes it |
| Addresses of members' phones met on the Wi-Fi, and the relays of each group | To sync again later |
| Language, appearance, notification setting, how the groups are sorted, which groups you marked as favorites and which changes you were already told about | UI preferences. Never sent, so other members do not see your favorites |

These values are deleted when you uninstall the app. A group is gone for good once every member has deleted it.

## Data sent off the device

Teili contacts only the following.

1. **Other members' phones on the same Wi-Fi.** Teili announces itself on the local network via mDNS (`_teili._tcp`) with a random name and a port, and syncs groups directly with other Teili phones. Group data is encrypted with the group key, which only members have.
2. **Nostr relays** (only for groups set to "Nostr Relay", the default for new groups). The preset relays are `relay.damus.io`, `nos.lol` and `relay.primal.net`. Teili publishes and fetches the group's entries there, encrypted with the group key and filed under a topic derived from it, with an expiry of 90 days. A group picture is split into a few entries of its own, filed under a second topic derived from the group key and the picture, and put there again every 30 days while the group is in use. The relays see neither the group's content nor who its members are, but like any server they see your IP address. Groups set to "Wi-Fi only" never use relays.
3. **`mempool.space`**, only when you tap "Pay with Lightning". Teili fetches the current BTC exchange rate from `https://mempool.space/api/v1/prices`. No identifying information is sent.
4. **The recipient's Lightning wallet server**, only when you tap "Pay with Lightning". Teili asks the server behind their Lightning address or LNURL-pay for an invoice of the amount you owe. If that server takes a comment, the invoice names the group, as in "Teili · Family", so the recipient knows what it is for. Like any server, it sees your IP address.

If you turn on notifications, Teili checks the Nostr relays of your groups in the background about every 15 minutes. It contacts nothing else for this.

Invite links start with `https://trepnickkev.github.io/Teili/join/#`, so messengers make them clickable. If Android opens such a link in the browser instead of Teili, the browser loads a small page from GitHub Pages, which like any server sees your IP address. The invite itself is the part after `#`, which browsers never send to a server. The page reads it on your phone, hands it to Teili and loads nothing else.

Scanning a QR code happens on your device only. Nothing is uploaded.

"Scan receipt" on the bill screen reads a photo of a receipt with Tesseract, an open-source text recognition that runs on your phone. The photo is never uploaded or shared. Teili deletes it right after reading it and keeps only what you save in the bill. A photo from your gallery stays where it is, untouched. A PDF you choose is read page by page and never uploaded, and it stays as it is. If the app it comes from only hands it over as a stream, Teili copies it to its private cache for reading and deletes the copy right after. Teili does **not** contact any server operated by the Teili project itself.

## Legal bases

- Splitting, syncing and paying with Lightning are what you use Teili for. The processing they need is based on Art. 6(1)(b) GDPR.
- That servers see your IP address cannot be avoided for a connection over the internet. This is based on our legitimate interest in offering a working app, Art. 6(1)(f) GDPR.
- Teili uses notifications and the camera only once you allow them in Android, and you can withdraw that in the Android settings at any time.

## Permissions

| Android permission | Purpose |
|---|---|
| `INTERNET` | Sync with members' phones and the Nostr relays, and the Lightning requests above |
| `ACCESS_NETWORK_STATE` | Know whether a Wi-Fi is connected before syncing nearby |
| `CHANGE_WIFI_MULTICAST_STATE` | Find other members' phones on the same Wi-Fi (mDNS) |
| `CAMERA` | Scan invite, sync and move codes and Lightning addresses, and take a photo of a receipt or a group picture |
| `POST_NOTIFICATIONS` | Optional notifications about new bills and members |
| `VIBRATE` | Let a notification vibrate, as set in Android |
| `WAKE_LOCK`, `RECEIVE_BOOT_COMPLETED` | Let the background check finish and keep it scheduled after a restart |

The camera is marked optional, so the app still installs on devices without one.

## Auto-backup and device transfer

Teili opts **out** of Android Auto Backup to Google Drive and of device-to-device transfer (`android:allowBackup="false"` and data-extraction rules that exclude all storage). A cloud copy of the identity key and the group keys would leave the members' phones without a password of yours protecting it. To move to a new phone, tap your avatar → Your identity → Move to a new phone.

## Backup files

Under your avatar → Your identity → Back up to a file, Teili writes a file with your identity key, your name and Lightning address, your favorites and sort order, and every group you are in with its key, all its bills, its members and its picture. The file is always encrypted with a password you choose, using Argon2id and XChaCha20-Poly1305. Teili never writes its content unencrypted anywhere. You choose where it goes with the system's save dialog, and it is only stored there. Teili sends it nowhere and keeps no copy. Nobody can recover a forgotten password. Anyone with the file and the password can act as you in your groups. Only the date of your last backup stays on this phone.

## App stores

If you install Teili from Google Play or F-Droid, these stores process data for downloads and updates under their own privacy policies. Teili itself sends them nothing.

## Children

Teili is not directed at children under 13.

## Your rights

Under the GDPR you have the right of access (Art. 15), rectification (Art. 16), erasure (Art. 17), restriction of processing (Art. 18), data portability (Art. 20) and to object to processing based on Art. 6(1)(f) (Art. 21). As we store no data about you, we can usually only confirm that we hold nothing. Your data is on your phone. You can edit or delete entries in the app, leave a group or uninstall the app. Entries already on other members' phones cannot be deleted by us.

You also have the right to lodge a complaint with a data protection supervisory authority, in particular in the EU member state of your habitual residence or place of work (Art. 77 GDPR).

## Open source

Teili is open source. The code that handles everything described above is publicly auditable at <https://github.com/TrepnickKev/Teili>.

## Contact

For questions, complaints or data requests, write to the email address under Controller above, or open an issue at <https://github.com/TrepnickKev/Teili/issues>.

## Changes

If this policy changes materially, the change will be reflected in the "Last updated" date above and noted in the release notes for the version that introduces the change.
