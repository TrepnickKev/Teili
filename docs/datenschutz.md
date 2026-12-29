---
title: Teili — Datenschutzerklärung
permalink: /datenschutz
---

# Teili — Datenschutzerklärung

*Stand: 29. Dezember 2026*

Teili ist eine Open-Source-App, mit der du Rechnungen in einer Gruppe aufteilst, mit Freunden, Familie oder der WG. Hier steht genau, welche Daten Teili verarbeitet, wohin sie gehen und was Teili **nicht** tut. Diese deutsche Fassung ist die maßgebliche. Eine englische Fassung gibt es unter [Privacy Policy](privacy).

## Das Wichtigste in Kürze

- Teili hat **kein Konto und keinen Teili-Server**. Du gibst keine E-Mail-Adresse, keine Telefonnummer und kein Passwort an.
- Eine Gruppe liegt nur auf den Handys ihrer Mitglieder. Die Handys tauschen sie direkt im selben WLAN aus oder über öffentliche Nostr-Relays, die nur verschlüsselte Daten sehen.
- Teili verwahrt und bewegt nie Geld. Bezahlt wird mit Lightning in deiner eigenen Wallet-App.
- **Keine Analyse, keine Werbung, keine fremden SDKs, keine Telemetrie.**
- Die Cloud-Sicherung bei Google und die Übertragung von Gerät zu Gerät sind ausgeschaltet. Auf ein neues Handy ziehst du mit dem Umzugscode oder einer Sicherungsdatei um.

## Verantwortlicher

Trepnick Solutions
Deutschland

E-Mail: <teili@trepnick.de>

Wir haben keinen Datenschutzbeauftragten, weil wir dazu nicht verpflichtet sind. Bei Fragen zum Datenschutz schreib uns an die oben genannte Adresse.

Vorab das Wichtigste. Fast alles, was unten beschrieben ist, passiert auf deinem Handy oder zwischen den Handys deiner Gruppe. Wir als Anbieter der App bekommen davon nichts zu sehen und speichern keine Daten über dich.

## Daten auf deinem Handy

| Was | Wozu |
|---|---|
| Dein Identitätsschlüssel (Ed25519) | Unterschreibt jeden deiner Einträge, damit niemand deine Rechnungen verändern kann. Liegt im Android-Keystore (über `flutter_secure_storage`) |
| Dein Anzeigename und, falls du sie einträgst, deine Lightning-Adresse oder dein LNURL-pay | Werden den Mitgliedern deiner Gruppen angezeigt |
| Deine Gruppen: Name, Symbol, Farbe, Währung, Mitglieder, Rechnungen, Zahlungen und der Gruppenschlüssel | Das eigentliche Aufteilen. Liegt im privaten Speicher der App |
| Ein Hintergrundbild für eine Gruppe | Wird allen Mitgliedern oben in der Gruppe angezeigt. Wird vorher auf dem Handy verkleinert und ohne Metadaten wie den Aufnahmeort mit dem Gruppenschlüssel verschlüsselt gesendet, wie die Rechnungen, im WLAN und über die Relays der Gruppe. Relays sehen nur verschlüsselte Daten. Entfernt es ein Mitglied, ist es für alle weg |
| Adressen von Handys anderer Mitglieder, die Teili im WLAN getroffen hat, und die Relays jeder Gruppe | Um später wieder zu synchronisieren |
| Sprache, Darstellung, Benachrichtigungs-Einstellung, wie die Gruppen sortiert sind, welche Gruppen du als Favoriten markiert hast und welche Änderungen dir schon gemeldet wurden | Einstellungen der App. Werden nie gesendet, andere Mitglieder sehen deine Favoriten also nicht |

Alles davon wird gelöscht, wenn du die App deinstallierst. Eine Gruppe ist endgültig weg, sobald alle Mitglieder sie gelöscht haben.

Was du in eine Gruppe einträgst (Rechnungen, Beträge, Namen), sehen alle Mitglieder dieser Gruppe. Du entscheidest selbst, wen du einlädst.

## Wohin Daten gehen

Teili spricht nur mit den folgenden Stellen.

1. **Handys anderer Mitglieder im selben WLAN.** Teili meldet sich im lokalen Netz per mDNS (`_teili._tcp`) mit einem zufälligen Namen und einem Port an und synchronisiert Gruppen direkt mit anderen Teili-Handys. Die Gruppendaten sind mit dem Gruppenschlüssel verschlüsselt, den nur Mitglieder haben. Das alles bleibt in deinem lokalen Netz.
2. **Nostr-Relays**, nur für Gruppen mit der Art der Synchronisation „Nostr Relay“ (Standard für neue Gruppen). Voreingestellt sind `relay.damus.io`, `nos.lol` und `relay.primal.net`. Teili legt dort die Einträge der Gruppe ab und holt sie ab, verschlüsselt mit dem Gruppenschlüssel und unter einem Thema, das aus ihm abgeleitet ist. Nach 90 Tagen verfallen sie. Ein Gruppenbild liegt in einigen eigenen Einträgen unter einem zweiten Thema, das aus dem Gruppenschlüssel und dem Bild abgeleitet ist, und wird alle 30 Tage neu abgelegt, solange die Gruppe genutzt wird. Die Relays sehen weder den Inhalt noch wer zur Gruppe gehört, aber wie jeder Server deine IP-Adresse. Die Relays werden von Dritten betrieben, für deren Umgang mit IP-Adressen gelten deren eigene Regeln. Gruppen mit „Nur WLAN“ nutzen nie Relays.
3. **`mempool.space`**, nur wenn du auf „Mit Lightning bezahlen“ tippst. Teili fragt dort den aktuellen Bitcoin-Kurs ab (`https://mempool.space/api/v1/prices`). Dabei wird nichts über dich mitgeschickt, der Server sieht aber deine IP-Adresse.
4. **Der Wallet-Server des Empfängers**, nur wenn du auf „Mit Lightning bezahlen“ tippst. Teili fragt den Server hinter dessen Lightning-Adresse oder LNURL-pay nach einer Rechnung über den Betrag, den du schuldest. Nimmt der Server einen Kommentar an, nennt die Rechnung die Gruppe, etwa „Teili · Familie“, damit der Empfänger weiß, wofür sie ist. Der Server sieht den Betrag, diesen Kommentar und deine IP-Adresse.

Wenn du Benachrichtigungen einschaltest, fragt Teili im Hintergrund etwa alle 15 Minuten die Relays deiner Gruppen nach Neuem. Die Benachrichtigung entsteht auf deinem Handy, einen Push-Dienst gibt es nicht.

Einladungslinks beginnen mit `https://trepnickkev.github.io/Teili/join/#`, damit Messenger sie anklickbar machen. Öffnet Android so einen Link im Browser statt in Teili, lädt der Browser eine kleine Seite von GitHub Pages, die wie jeder Server deine IP-Adresse sieht. Die Einladung selbst steht hinter dem `#`, und diesen Teil schicken Browser nie an einen Server. Die Seite liest ihn auf deinem Handy, gibt ihn an Teili weiter und lädt sonst nichts.

Die Kamera nutzt Teili zum Scannen von QR-Codes (Einladungen, Sync- und Umzugscodes, Lightning-Adressen) und für Fotos von Belegen und Gruppenbildern. Die Erkennung läuft auf dem Handy. Belegfotos werden weder gespeichert noch hochgeladen. Ein Gruppenbild wird verkleinert und verschlüsselt mit der Gruppe geteilt, wie oben beschrieben.

„Beleg scannen“ auf dem Rechnungsbildschirm liest das Foto eines Belegs mit Tesseract, einer quelloffenen Texterkennung, die auf deinem Handy läuft. Das Foto wird nie hochgeladen oder geteilt. Teili löscht es direkt nach dem Lesen und behält nur, was du in der Rechnung speicherst. Ein Foto aus deiner Galerie bleibt unverändert, wo es ist. Eine PDF, die du auswählst, wird Seite für Seite gelesen, nie hochgeladen und bleibt unverändert. Gibt die App, aus der sie kommt, sie nur als Datenstrom heraus, kopiert Teili sie zum Lesen in seinen privaten Zwischenspeicher und löscht die Kopie direkt danach.

Teili spricht mit **keinem** Server, den wir selbst betreiben.

## Umzug auf ein neues Handy

Unter deinem Avatar → Deine Identität → Auf ein neues Handy umziehen zeigt Teili einen Code mit deinem Schlüssel, deinem Namen und den Schlüsseln deiner Gruppen, auf Wunsch mit einer Passphrase verschlüsselt. Der Code wird nur angezeigt, und was du damit machst, entscheidest du. Wer ihn hat, kann in deinen Gruppen als du auftreten. Zeig ihn deshalb nur deinem neuen Handy.

## Sicherung in einer Datei

Unter deinem Avatar → Deine Identität → In einer Datei sichern schreibt Teili eine Datei mit deinem Schlüssel, deinem Namen und deiner Lightning-Adresse, deinen Favoriten und der Sortierung sowie allen deinen Gruppen mit ihrem Schlüssel, allen Rechnungen, den Mitgliedern und dem Gruppenbild. Die Datei ist immer mit einem Passwort verschlüsselt, das du wählst, über Argon2id und XChaCha20-Poly1305. Unverschlüsselt schreibt Teili ihren Inhalt nirgends hin. Wo sie liegt, wählst du im Speichern-Dialog des Systems, und nur dort wird sie gespeichert. Teili schickt sie nirgends hin und behält keine Kopie. Ein vergessenes Passwort kann niemand wiederherstellen. Wer die Datei und das Passwort hat, kann in deinen Gruppen als du auftreten. Auf diesem Handy bleibt nur das Datum deiner letzten Sicherung.

## Rechtsgrundlagen

- Das Aufteilen, Synchronisieren und Bezahlen mit Lightning sind die Funktionen, für die du Teili nutzt. Die dafür nötige Verarbeitung stützt sich auf Art. 6 Abs. 1 lit. b DSGVO.
- Dass Server dabei technisch deine IP-Adresse sehen, lässt sich bei einer Verbindung über das Internet nicht vermeiden. Grundlage ist unser berechtigtes Interesse, die App funktionsfähig anzubieten, Art. 6 Abs. 1 lit. f DSGVO.
- Benachrichtigungen und Kamera nutzt Teili nur, wenn du sie in Android erlaubst. Du kannst die Erlaubnis jederzeit in den Android-Einstellungen zurücknehmen.

## Berechtigungen

| Android-Berechtigung | Wozu |
|---|---|
| `INTERNET` | Sync mit Handys der Mitglieder und den Nostr-Relays, Lightning-Abfragen |
| `ACCESS_NETWORK_STATE` | Erkennen, ob ein WLAN verbunden ist, bevor in der Nähe synchronisiert wird |
| `CHANGE_WIFI_MULTICAST_STATE` | Handys anderer Mitglieder im selben WLAN finden (mDNS) |
| `CAMERA` | QR-Codes scannen, Belege fotografieren und Gruppenbilder aufnehmen |
| `POST_NOTIFICATIONS` | Optionale Benachrichtigungen über neue Rechnungen und Mitglieder |
| `VIBRATE` | Eine Benachrichtigung vibrieren lassen, wie in Android eingestellt |
| `WAKE_LOCK`, `RECEIVE_BOOT_COMPLETED` | Die Prüfung im Hintergrund zu Ende bringen und nach einem Neustart weiter planen |

## Cloud-Sicherung

Teili schaltet die automatische Sicherung bei Google Drive und die Übertragung von Gerät zu Gerät ab (`android:allowBackup="false"` und Regeln, die alle Speicherbereiche ausschließen). Eine Kopie des Identitätsschlüssels und der Gruppenschlüssel in der Cloud würde die Handys der Mitglieder verlassen, ohne dass ein Passwort von dir sie schützt. Für eine eigene Sicherung gibt es die Sicherungsdatei oben.

## App-Stores

Wenn du Teili über Google Play oder F-Droid installierst, verarbeiten diese Stores beim Herunterladen und Aktualisieren Daten nach ihren eigenen Datenschutzerklärungen. Darauf haben wir keinen Einfluss. Teili selbst schickt den Stores nichts.

## Kinder

Teili richtet sich nicht an Kinder unter 13 Jahren und verarbeitet keine Daten speziell über Kinder.

## Deine Rechte

Du hast nach der DSGVO das Recht auf Auskunft (Art. 15), Berichtigung (Art. 16), Löschung (Art. 17), Einschränkung der Verarbeitung (Art. 18), Datenübertragbarkeit (Art. 20) und Widerspruch gegen eine Verarbeitung auf Grundlage von Art. 6 Abs. 1 lit. f (Art. 21).

Weil wir keine Daten über dich speichern, können wir dir meist nur bestätigen, dass wir nichts haben. Deine Daten liegen auf deinem Handy. Du kannst Einträge in der App bearbeiten und löschen, eine Gruppe verlassen oder die App deinstallieren. Einträge, die schon auf den Handys anderer Mitglieder liegen, können wir nicht löschen.

Du kannst dich außerdem bei einer Datenschutz-Aufsichtsbehörde beschweren, insbesondere in dem Mitgliedstaat deines Wohnorts oder Arbeitsplatzes (Art. 77 DSGVO).

## Open Source

Der Quellcode von Teili ist öffentlich. Alles, was hier beschrieben ist, lässt sich unter <https://github.com/TrepnickKev/Teili> nachprüfen.

## Änderungen

Wenn sich diese Erklärung wesentlich ändert, passen wir das Datum „Stand“ oben an und erwähnen die Änderung in den Versionshinweisen der betreffenden Version.
