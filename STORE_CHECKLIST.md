# Release checklist for Google Play and F-Droid

The in-repo work is done. It covers release signing from `android/key.properties`, R8 and
resource shrinking, split APKs with F-Droid version codes, a reproducible
native build, the release workflow (`.github/workflows/build.yml`), store
texts in `fastlane/metadata/android/` and the privacy policy in `docs/`. This
file lists the steps that happen **outside** the repo.

## One-time setup

- [ ] **Make the repository public** at <https://github.com/TrepnickKev/Teili/settings>.
  F-Droid and the privacy policy page both need it.
- [ ] **Create the upload keystore** on your own machine and keep a backup
  outside the repo. If it is lost, F-Droid and sideloaded installs cannot be
  updated any more. Create it with this command.

  ```sh
  keytool -genkeypair -v -keystore teili-release.jks -keyalg RSA -keysize 4096 -validity 10000 -alias teili
  ```

- [ ] **Add the repository secrets** at
  <https://github.com/TrepnickKev/Teili/settings/secrets/actions>, as listed below.

  | Secret | Value |
  |---|---|
  | `RELEASE_KEYSTORE_BASE64` | The keystore, base64-encoded (`base64 -w0 teili-release.jks`, or `[Convert]::ToBase64String([IO.File]::ReadAllBytes("teili-release.jks"))` in PowerShell) |
  | `RELEASE_KEYSTORE_PASSWORD` | The keystore password |
  | `RELEASE_KEY_ALIAS` | The key alias, e.g. `teili` |
  | `RELEASE_KEY_PASSWORD` | The key password |
  | `PLAY_SERVICE_ACCOUNT_JSON` | Optional. The Google Play service account key (JSON). Without it the workflow skips the Play upload |

- [ ] **Enable GitHub Pages** at <https://github.com/TrepnickKev/Teili/settings/pages>
  → Source: deploy from branch → `main` / `/docs`. The privacy policy is then at
  <https://trepnickkev.github.io/Teili/privacy>.

## Google Play

- [ ] **Create the app** in the Play Console → All apps → Create app, with these details.
  - Package name: `com.teili.split` *(IRREVERSIBLE, matches `applicationId`)*
  - App name: `Teili`. On the store listing, enter the longer title per
    language: `Teili - Private bill splitting` (en-US) and
    `Teili - Kosten privat teilen` (de-DE). `title.txt` stays `Teili`,
    because F-Droid shows it as the app name
  - Category: `Finance`
  - Free / no in-app purchases / no ads
- [ ] **Play App Signing**: on the first upload, your keystore becomes the
  upload key and Google holds the app signing key. Play installs are therefore
  signed by Google. To switch between Play and F-Droid or GitHub APKs, users
  uninstall first and move with the move code.
- [ ] **Service account** for the upload: Play Console → Setup → API access,
  grant it release rights for Teili, then put its JSON key in
  `PLAY_SERVICE_ACCOUNT_JSON`. The Play API only accepts uploads to an app
  that already has one release, so upload the first AAB by hand.

### App-content forms

- [ ] **Privacy policy URL**: `https://trepnickkev.github.io/Teili/privacy`
- [ ] **App access**: all functionality is available without special access
  (no login).
- [ ] **Ads**: No
- [ ] **Content rating**: utility/finance, no violence, no gambling, no user
  chat. Expect PEGI 3 / ESRB Everyone.
- [ ] **Target audience**: 18+ (a bill-splitting tool, not directed at children)
- [ ] **Data safety**:
  - No data collected by the developer. Everything stays on the device or is
    exchanged encrypted between the members' phones.
  - Shared off the device are group entries, end-to-end encrypted, to the
    user's chosen Nostr relays. For Lightning payments only, Teili also sends a
    price request to mempool.space and an invoice request to the recipient's
    wallet server.
  - No analytics, advertising or crash reporting.
- [ ] **Financial features**: none of the listed ones. Teili records who owes
  whom and can hand a Lightning invoice to the user's own wallet app. It never
  holds, sends or exchanges money.

### Store listing assets

The texts come from `fastlane/metadata/android/<locale>/` (title, short and
full description, changelogs) and the 512 px icon from
`fastlane/metadata/android/en-US/images/icon.png`. The phone screenshots
(`images/phoneScreenshots/`, F-Droid shows them too) and the 1024×500 feature
graphic (`images/featureGraphic.png`, Play only) are there per language, and
`tool/store_screenshots/` remakes them. Upload them by hand in the Play
Console, as the workflow only uploads the AAB.

### Testing track gate

New developer accounts need a closed test with at least 12 testers for 14
days before the Production track opens. The workflow uploads to the
Internal testing track.

## F-Droid

F-Droid rebuilds each release from source and checks that its APKs match the
ones on the GitHub release (reproducible build). It then ships them with the
same signature as the GitHub APKs, so the two can update each other.

- [ ] **Bump the build number before each publish.** Raise the number after
  `+` in `pubspec.yaml` (for example `0.1.0+2` to `0.1.1+3`) and add its
  changelogs, as described under "Releasing" in the README. Google Play
  refuses a version code it has seen before, also one from an AAB uploaded by
  hand, and the workflow stops early if the code is not higher than the one of
  the last release tag.
- [ ] **Release on GitHub first** (see "Releasing" in the README), so a tag
  `v<version>` and the signed APKs exist.
- [ ] **Get the certificate fingerprint** for `AllowedAPKSigningKeys` with this command.

  ```sh
  keytool -list -v -keystore teili-release.jks -alias teili | grep SHA256
  ```

  Use it lowercase and without colons.
- [ ] **Open a merge request** on <https://gitlab.com/fdroid/fdroiddata> adding
  `metadata/com.teili.split.yml`. Below is a draft based on EmberSpark's
  recipe, with one build entry per ABI. Flutter comes from the `flutter`
  srclib, because this repository uses SHA-256 object IDs and cannot hold
  Flutter as a submodule.

```yaml
Categories:
  - Money
License: GPL-3.0-only
AuthorName: Trepnick Solutions
SourceCode: https://github.com/TrepnickKev/Teili
IssueTracker: https://github.com/TrepnickKev/Teili/issues
Changelog: https://github.com/TrepnickKev/Teili/releases
Bitcoin: bc1qcvm7vc3cqt3dazjj9pqvxdg0pxuxf3jtdaf5la

AutoName: Teili

RepoType: git
Repo: https://github.com/TrepnickKev/Teili.git

Builds:
  - versionName: 0.6.0
    versionCode: 91
    commit: v0.6.0
    sudo:
      - mkdir -p /home/runner/work/Teili
      - chown -R vagrant /home/runner
    output: build/app/outputs/flutter-apk/app-armeabi-v7a-release.apk
    binary: https://github.com/TrepnickKev/Teili/releases/download/v%v/Teili-v%v-armeabi-v7a.apk
    srclibs:
      - flutter@3.50.2
      - tesseract4android@4.9.0
    rm:
      - ios
    prebuild:
      - mkdir .tesseract4android
      - cp -a $$tesseract4android$$/tesseract4android .tesseract4android/
      - rm -rf .tesseract4android/tesseract4android/src/androidTest
      - export repo=/home/runner/work/Teili/Teili
      - cd ..
      - mv com.teili.split $repo
      - pushd $repo
      - cp -a $$flutter$$ .flutter
      - export PUB_CACHE=$(pwd)/.pub-cache
      - .flutter/bin/flutter config --no-analytics
      - .flutter/bin/flutter pub get --enforce-lockfile
      - popd
      - mv $repo com.teili.split
    scanignore:
      - .flutter/bin/cache
      - assets/tessdata
    scandelete:
      - .flutter
      - .pub-cache
    build:
      - export repo=/home/runner/work/Teili/Teili
      - cd ..
      - mv com.teili.split $repo
      - pushd $repo
      - export PUB_CACHE=$(pwd)/.pub-cache TEILI_UNSIGNED_RELEASE=1
      - .flutter/bin/flutter build apk --release --split-per-abi --target-platform=android-arm
      - popd
      - mv $repo com.teili.split
    ndk: r28c

  # Two more entries like the one above:
  #   versionCode 92, app-arm64-v8a-release.apk, Teili-v%v-arm64-v8a.apk,
  #     --target-platform=android-arm64
  #   versionCode 93, app-x86_64-release.apk, Teili-v%v-x86_64.apk,
  #     --target-platform=android-x64

AllowedAPKSigningKeys: <sha256 of your certificate, lowercase, no colons>

AutoUpdateMode: Version
UpdateCheckMode: Tags ^v\d+\.\d+\.\d+$
VercodeOperation:
  - '%c * 10 + 1'
  - '%c * 10 + 2'
  - '%c * 10 + 3'
UpdateCheckData: pubspec.yaml|version:\s.+\+(\d+)|.|version:\s(.+)\+
CurrentVersion: 0.6.0
CurrentVersionCode: 93
```

  When Flutter is updated, change `FLUTTER_VERSION` in the workflow and the
  `flutter@` srclib in the recipe together, or the APKs differ.

  "Scan receipt" uses Tesseract4Android, whose native code (Tesseract,
  Leptonica, libjpeg, libpng) the Android build compiles from source with the
  app's NDK and `reproducible.cmake`, like the plugins' native code. CI gets
  the source with `tool/fetch_tesseract4android.sh`, F-Droid with the
  `tesseract4android` srclib that is already in fdroiddata. The prebuild
  copies only its library module, without the test data, to the place the
  script puts it. When the script moves to a new tag, change the srclib's
  `@` version with it. The two `.traineddata` files in `assets/tessdata` are
  Tesseract's language data from tessdata_fast (Apache 2.0). They are models,
  not code, which is why the recipe lists them under `scanignore`. Their
  source commit and checksums are in `assets/tessdata/README.md`, for the
  F-Droid reviewer.

## Android App Links

Invite links (`https://trepnickkev.github.io/Teili/join/#…`) open Teili
directly once Android has verified that the domain belongs to the app. Until
then they open the join page in the browser, which hands them on to Teili.
Android looks for the proof at the root of the domain, which only the user
site repository TrepnickKev/trepnickkev.github.io can serve. Its files are
ready in `tool/user-site`.

- [ ] **Add the Play signing key.** In Play Console, open Test and release,
  then App integrity, then App signing. Copy the SHA-256 of the "App signing
  key certificate" and put it in `tool/user-site/.well-known/assetlinks.json`
  in place of `PLAY_APP_SIGNING_KEY_SHA256_FROM_PLAY_CONSOLE`, uppercase with
  colons. Never publish the file with the placeholder still in it. The other
  entry is the release key that signs the GitHub APKs. Check it with
  `apksigner verify --print-certs` on a GitHub release APK.
- [ ] **Create the public repository** TrepnickKev/trepnickkev.github.io on
  GitHub and push the contents of `tool/user-site` to its `main` branch,
  including the `.well-known` folder. In its settings, under Pages, deploy
  from the branch `main` and the folder `/`.
- [ ] **Check the file.** <https://trepnickkev.github.io/.well-known/assetlinks.json>
  must show the JSON, and <https://trepnickkev.github.io/Teili/> must still
  show Teili's pages. Then test the domain with Google's Statement List Tester
  at <https://developers.google.com/digital-asset-links/tools/generator>, for
  the host `trepnickkev.github.io` and the package `com.teili.split`.
- [ ] **Check a phone.** Android verifies when the app is installed or
  updated, so install a new build first. Then run
  `adb shell pm get-app-links com.teili.split`. The domain should show as
  `verified`. To ask again without reinstalling, run
  `adb shell pm verify-app-links --re-verify com.teili.split`.
- [ ] **F-Droid.** The recipe above plans a reproducible build, so F-Droid
  ships the APK with the same signature as GitHub and nothing needs adding.
  Should F-Droid ever sign Teili with its own key, add that key's SHA-256 as a
  third entry, or links on F-Droid installs fall back to the join page.

A debug build is signed with the debug key and is never verified. Its links
always take the way through the join page.

## Notes for the next changelog

Things the next release's changelog has to say, collected as they come up.
Remove them once they are in a changelog.

- **Group order**: only bills, payments and people joining or leaving move a
  group to the top of the list, no longer its look, picture, name or
  categories.
- **Sorting and favorites**: the groups can be sorted by latest change, by
  name or with favorites first. A long press on a card or the group's menu
  marks a favorite with a star, kept on this phone only.
- **Icons instead of kinds**: a group gets its own icon and colour instead
  of a kind. The icon is picked from about 380 icons with a search in
  English and German. Without one picked it follows the group's name, so
  "Skiing 2027" gets skis. Existing groups keep their icon and colour.
- **More colours**: six new colours Mint, Sky, Slate, Plum, Sand and Lime
  (German Mint, Himmelblau, Schiefer, Pflaume, Sand, Limette), 14 in all,
  sorted by hue in the picker.

## Changelog style

The changelogs in `fastlane/metadata/android/*/changelogs` have one line per
change, at most 500 characters per file, grouped as ➕, ⭐, 🩹 and ⛔ with no
space after the emoji.

- **English**: ➕Added …, ⭐Changed …, 🩹Fixed …, ⛔Removed …
- **German**: "hinzugefügt" or "entfernt" goes at the end, as in
  "➕Ungleich aufteilen hinzugefügt". ⭐ lines just describe the change, with
  no "Geändert", as in "⭐Der Sync-Knopf synchronisiert sofort". 🩹 lines
  start with "Ein Fehler wurde behoben", as in "🩹Ein Fehler wurde behoben,
  durch den Rechnungen doppelt gespeichert wurden".
- No comma before "and" or "und". Where German needs one to close a
  clause, split the sentence instead.
- Small cosmetic changes, such as a logo or an icon in a new place, are
  not listed. Only what changes how Teili is used goes in.

## Per-release smoke check (release build, R8)

- [ ] Create a group, scan an invite QR on a second phone (zxing + CameraX under R8)
- [ ] Sync on the same Wi-Fi (bonsoir mDNS under R8)
- [ ] Sync over the relays and get a notification with the app closed (workmanager, flutter_local_notifications under R8)
- [ ] Move code: restore on a fresh install (flutter_secure_storage under R8)
- [ ] Pay with Lightning opens the wallet app (url_launcher, LNURL-pay)
- [ ] About shows the version of the release tag

If a path crashes only in the release build, add the missing `-keep` rule to
`android/app/proguard-rules.pro`.

## Yearly

- **`targetSdk`**: Google Play raises the floor every August. Update
  `targetSdk` in `android/app/build.gradle.kts` before that year's deadline.
- **Privacy policy**: check `docs/privacy.md` whenever a permission, a
  network host or a stored field is added.
