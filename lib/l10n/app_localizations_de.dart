// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get commonCancel => 'Abbrechen';

  @override
  String get commonSave => 'Speichern';

  @override
  String get commonContinue => 'Weiter';

  @override
  String get commonCreate => 'Erstellen';

  @override
  String get commonDelete => 'Löschen';

  @override
  String get commonPaste => 'Einfügen';

  @override
  String get commonScanQr => 'QR scannen';

  @override
  String get commonCopied => 'Kopiert';

  @override
  String get commonNo => 'Nein';

  @override
  String get commonShow => 'Anzeigen';

  @override
  String get commonHide => 'Verbergen';

  @override
  String get commonSomeone => 'Jemand';

  @override
  String get datePatternWeekdayDayMonth => 'EEE, d. MMM';

  @override
  String get datePatternWeekdayDayMonthYear => 'EEE, d. MMM y';

  @override
  String get datePatternDayMonth => 'd. MMM';

  @override
  String get datePatternDayMonthYear => 'd. MMM y';

  @override
  String get datePatternDay => 'd.';

  @override
  String get dateToday => 'Heute';

  @override
  String get dateYesterday => 'Gestern';

  @override
  String dateRange(String first, String last) {
    return '$first – $last';
  }

  @override
  String dateWithTime(String day, String time) {
    return '$day, $time';
  }

  @override
  String get welcomeAnotherAvatar => 'Anderer Avatar';

  @override
  String get welcomeIntro =>
      'Das bist du. Dein Avatar entsteht aus einem Schlüssel, der auf diesem Handy erzeugt wurde. Es gibt kein Konto und keinen Server. Würfle, bis er dir gefällt. Sobald du eine Gruppe erstellst oder einer beitrittst, bleibt er fest, auch wenn du später auf ein neues Handy umziehst.';

  @override
  String get welcomeNameLabel => 'Dein Name, wie deine Freunde ihn sehen';

  @override
  String get restoreFromOldPhone => 'Vom alten Handy übernehmen';

  @override
  String get homeJoinGroup => 'Gruppe beitreten';

  @override
  String get homeSettings => 'Einstellungen';

  @override
  String get homeEmpty =>
      'Noch keine Gruppen.\nErstelle eine oder tritt mit einer Einladung von Freunden bei.\n\nGruppen liegen nur auf den Handys ihrer Mitglieder.';

  @override
  String get groupJoining => 'Beitritt läuft…';

  @override
  String get homeWaitingForSync =>
      'Wartet auf den ersten Sync mit einem Mitglied';

  @override
  String memberCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Mitglieder',
      one: '1 Mitglied',
    );
    return '$_temp0';
  }

  @override
  String billCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Rechnungen',
      one: '1 Rechnung',
    );
    return '$_temp0';
  }

  @override
  String get homeNewGroup => 'Neue Gruppe';

  @override
  String get homeGroupNameLabel => 'Name (z. B. Lissabon-Trip, WG)';

  @override
  String get homeCurrencyLabel => 'Währung';

  @override
  String get homeScanInviteQr => 'Einladungs-QR-Code scannen';

  @override
  String get homePasteInviteLink => 'Einladungslink einfügen';

  @override
  String get homeScanInvite => 'Einladung scannen';

  @override
  String get homeNotAnInvite => 'Das ist keine Teili-Einladung';

  @override
  String get homeJoinedWaiting =>
      'Beigetreten. Die Rechnungen kommen beim nächsten Sync mit einem Mitglied.';

  @override
  String homeJoinedSynced(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Beigetreten, $count Einträge synchronisiert.',
      one: 'Beigetreten, 1 Eintrag synchronisiert.',
    );
    return '$_temp0';
  }

  @override
  String get homeYourName => 'Dein Name';

  @override
  String get settingsTitle => 'Einstellungen';

  @override
  String get settingsNotificationsDenied =>
      'Teili darf keine Benachrichtigungen zeigen. Du kannst sie in den Android-Einstellungen erlauben.';

  @override
  String get settingsNotifications => 'Benachrichtigungen';

  @override
  String get settingsNotificationsInfo =>
      'Sagt dir Bescheid über neue Rechnungen und Mitglieder, während Teili geschlossen ist. Teili fragt etwa alle 15 Minuten bei den Nostr-Relays nach, Android wartet manchmal länger, um Akku zu sparen. Gruppen mit „Nur WLAN“ werden nicht geprüft.';

  @override
  String get settingsNotificationsAndroidOnly =>
      'Vorerst nur unter Android verfügbar.';

  @override
  String get settingsLightningAddress => 'Lightning-Adresse';

  @override
  String get settingsLightningAddressEmpty =>
      'Optional. Damit können andere dir per Lightning Geld zurückzahlen';

  @override
  String get settingsAbout => 'Über Teili';

  @override
  String get settingsLanguage => 'Sprache';

  @override
  String get settingsTheme => 'Darstellung';

  @override
  String get settingsThemeSystem => 'Wie das System';

  @override
  String get settingsThemeLight => 'Hell';

  @override
  String get settingsThemeDark => 'Dunkel';

  @override
  String get settingsLanguageSystem => 'Systemsprache';

  @override
  String get aboutAddressCopied => 'Adresse kopiert';

  @override
  String get aboutNoWallet =>
      'Keine Lightning-Wallet gefunden. Adresse kopiert.';

  @override
  String aboutVersion(String version) {
    return 'Version $version';
  }

  @override
  String get aboutLicense => 'Lizenziert unter der GNU GPL v3';

  @override
  String get aboutDescription =>
      'Teili teilt Rechnungen innerhalb einer Gruppe auf. Jede Gruppe liegt nur auf den Handys ihrer Mitglieder und wird direkt zwischen ihnen synchronisiert, oder über Nostr-Relays, die nur verschlüsselte Daten sehen. Es gibt kein Konto und keinen Teili-Server. Sobald alle Mitglieder eine Gruppe gelöscht haben, ist sie weg.';

  @override
  String get aboutLicenses => 'Open-Source-Lizenzen';

  @override
  String get aboutSupport => 'Entwicklung unterstützen';

  @override
  String get aboutSupportText =>
      'Teili entsteht in der Freizeit. Wenn es dir das Aufteilen von Rechnungen mit Freunden leichter macht, freue ich mich über ein paar Sats per Lightning oder Bitcoin. Jeder Beitrag hält das Projekt am Leben. Danke! Fehlermeldungen oder Wünsche auf GitHub sind genauso willkommen.';

  @override
  String get aboutDonate => 'Spenden per Lightning oder Bitcoin';

  @override
  String get aboutNoBrowser => 'Kein Browser gefunden. Link kopiert.';

  @override
  String get aboutContributeOnGithub => 'Auf GitHub mitwirken';

  @override
  String get aboutCopyAddress => 'Adresse kopieren';

  @override
  String get groupSyncNow => 'Jetzt synchronisieren';

  @override
  String get groupSyncWithCode => 'Mit Code synchronisieren';

  @override
  String get groupSyncNobody =>
      'Niemand aus der Gruppe erreicht. Prüf die Verbindung und versuch es noch mal.';

  @override
  String get groupInvite => 'Jemanden einladen';

  @override
  String get groupSyncMode => 'Art der Synchronisation';

  @override
  String get groupDeleteFromPhone => 'Von diesem Handy löschen';

  @override
  String get groupTabBills => 'Rechnungen';

  @override
  String get groupTabBalances => 'Salden';

  @override
  String get groupTabMembers => 'Mitglieder';

  @override
  String get groupNotJoinedYet =>
      'Du siehst die Gruppe nach deinem ersten Sync mit einem Mitglied.\nTippe auf den Sync-Knopf und scanne dann den Sync-Code eines Mitglieds oder füge ihn ein.';

  @override
  String get groupAddBill => 'Rechnung hinzufügen';

  @override
  String groupInviteTitle(String group) {
    return 'Zu $group einladen';
  }

  @override
  String get groupInviteExplanation =>
      'Lass das neue Mitglied diesen Code in Teili scannen, oder teile den Link. Ein Tipp darauf öffnet Teili. Mit diesem Code kann jeder beitreten, teile ihn also nur mit Leuten, die du einlädst.\n\nIm selben WLAN holt sich das andere Handy sofort alle Rechnungen.';

  @override
  String get groupShowSyncCode => 'Meinen Sync-Code zeigen';

  @override
  String get groupScanSyncCode => 'Sync-Code eines Mitglieds scannen';

  @override
  String get groupPasteSyncLink => 'Sync-Link eines Mitglieds einfügen';

  @override
  String groupSyncedNew(int count) {
    return 'Synchronisiert. $count neu';
  }

  @override
  String get groupSyncedNothing => 'Synchronisiert. Nichts Neues';

  @override
  String get groupSyncNobodyWifiOnly =>
      'Niemand aus der Gruppe erreicht. Prüf die Verbindung oder nutz „Mit Code synchronisieren“ im Menü.';

  @override
  String get groupConnectWifi =>
      'Verbinde dich mit einem WLAN, um in der Nähe zu synchronisieren';

  @override
  String get groupSyncCodeTitle => 'Sync-Code';

  @override
  String get groupSyncCodeExplanation =>
      'Ein anderes Mitglied im selben WLAN scannt diesen Code, dann tauscht ihr alle neuen Rechnungen in beide Richtungen aus.';

  @override
  String get groupPasteSyncLinkTitle => 'Sync-Link einfügen';

  @override
  String get groupScanSyncCodeTitle => 'Sync-Code scannen';

  @override
  String get groupCodeNotForGroup =>
      'Dieser Code gehört nicht zu dieser Gruppe';

  @override
  String groupSyncFailed(String error) {
    return 'Sync fehlgeschlagen: $error';
  }

  @override
  String get syncModeNostr => 'Nostr Relay';

  @override
  String get syncModeWlan => 'Nur WLAN';

  @override
  String get syncModeNostrInfo =>
      'Alle Mitglieder bleiben auf dem neuesten Stand, egal wo sie sind. Öffentliche Nostr-Relays geben die Änderungen weiter. Sie speichern nur verschlüsselte Einträge und können sie nicht lesen. Nach 90 Tagen laufen die Einträge ab.';

  @override
  String get syncModeWlanInfo =>
      'Nichts verlässt dein WLAN, aber Handys synchronisieren sich nur, wenn zwei Mitglieder Teili gleichzeitig im selben Netz offen haben. Unterwegs hinzugefügte Rechnungen tauchen erst später auf. Neue Mitglieder sehen nichts, bis sie jemanden aus der Gruppe treffen. Solange die App geschlossen ist, gibt es keine Benachrichtigungen.';

  @override
  String get syncModeForEveryone =>
      'Das ändert die Einstellung für alle Mitglieder der Gruppe.';

  @override
  String get groupDeleteTitle => 'Von diesem Handy löschen?';

  @override
  String get groupDeleteText =>
      'Die Gruppe und alle ihre Rechnungen werden von diesem Handy entfernt. Die anderen Mitglieder behalten ihre Kopien. Erst wenn alle sie gelöscht haben, ist sie weg.';

  @override
  String get billsEmpty =>
      'Noch keine Rechnungen. Tippe auf +, um eine hinzuzufügen.';

  @override
  String billSettlement(String from, String to) {
    return '$from hat $to bezahlt';
  }

  @override
  String billPaidBy(String name) {
    return 'Bezahlt von $name';
  }

  @override
  String billSplitWays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'auf $count Personen aufgeteilt',
    );
    return '$_temp0';
  }

  @override
  String billForOne(String name) {
    return 'für $name';
  }

  @override
  String get billSplitByPercentage => 'nach Prozent aufgeteilt';

  @override
  String billLine(String paidBy, String split) {
    return '$paidBy · $split';
  }

  @override
  String get billSettledWithLightning => 'Mit Lightning ausgeglichen';

  @override
  String billDeleteTitle(String title) {
    return '„$title“ löschen?';
  }

  @override
  String get balancesAllSettled => 'Alles ausgeglichen';

  @override
  String get balancesToSettle => 'Wer zahlt wem';

  @override
  String balancesPays(String from, String to) {
    return '$from zahlt an $to';
  }

  @override
  String get balancesPayWithLightning => 'Mit Lightning bezahlen';

  @override
  String membersYou(String name) {
    return '$name (du)';
  }

  @override
  String get membersLeft => 'Ausgetreten';

  @override
  String get membersAddToEarlierBills => 'Zu früheren Rechnungen hinzufügen';

  @override
  String get expenseEnterDescriptionAmount =>
      'Gib eine Beschreibung und einen Betrag ein';

  @override
  String get expenseEnterPercentages =>
      'Gib für alle in der Rechnung einen Prozentsatz über 0 ein';

  @override
  String expensePercentagesWrong(String total) {
    return 'Die Prozentsätze ergeben zusammen $total %. Sie müssen 100 % ergeben.';
  }

  @override
  String get expenseHistory => 'Verlauf';

  @override
  String get expenseAddTitle => 'Rechnung hinzufügen';

  @override
  String get expenseEditTitle => 'Rechnung bearbeiten';

  @override
  String get expenseDescription => 'Beschreibung';

  @override
  String get expenseAmount => 'Betrag';

  @override
  String get expenseDate => 'Datum der Rechnung';

  @override
  String get expensePaidBy => 'Bezahlt von';

  @override
  String get expenseSplitEqually => 'Gleich aufteilen';

  @override
  String get expenseByPercentage => 'Nach Prozent';

  @override
  String expensePercentTotal(String total) {
    return 'Gesamt $total % von 100 %';
  }

  @override
  String get expenseSplitHow => 'Aufteilung';

  @override
  String get expenseSplitUnequally => 'Ungleich aufteilen';

  @override
  String get expenseByShares => 'Nach Anteilen';

  @override
  String get expenseEnterAmountFirst => 'Gib zuerst den Betrag ein';

  @override
  String get expenseEnterAmounts =>
      'Gib für alle in der Rechnung einen Betrag über 0 ein';

  @override
  String get expenseExactDone => 'Ergibt genau den Betrag';

  @override
  String expenseExactLeft(String amount) {
    return 'Noch $amount aufzuteilen';
  }

  @override
  String expenseExactOver(String amount) {
    return '$amount zu viel';
  }

  @override
  String get expenseEnterShares =>
      'Gib für alle in der Rechnung einen Anteil über 0 ein';

  @override
  String expenseSharesTotal(String total) {
    return 'Gesamt $total';
  }

  @override
  String get billSplitUnequally => 'ungleich aufgeteilt';

  @override
  String get billSplitByShares => 'nach Anteilen aufgeteilt';

  @override
  String get changeSplitUnequally => 'ungleich aufgeteilt';

  @override
  String get changeSplitByShares => 'nach Anteilen aufgeteilt';

  @override
  String get changeNewAmounts => 'neue Beträge';

  @override
  String get changeNewShares => 'neue Anteile';

  @override
  String get identityTitle => 'Deine Identität';

  @override
  String get identityIntro =>
      'Dein Avatar und deine Mitglieds-ID entstehen aus einem Schlüssel, den es nur auf diesem Handy gibt. Um sie auf einem neuen Handy zu behalten, ziehst du sie mit einem Code um, auf Wunsch mit einer Passphrase geschützt. Deine Gruppen kommen mit.';

  @override
  String get identityMove => 'Auf ein neues Handy umziehen';

  @override
  String get identityMoveInfo =>
      'Zeigt einen Code, den du auf dem neuen Handy scannst';

  @override
  String get identityRestoreInfo =>
      'Als das Mitglied weitermachen, das du auf deinem alten Handy warst';

  @override
  String get identityRestoreNotPossible =>
      'Nur möglich, solange dieses Handy noch keine Gruppe hat';

  @override
  String get identityAnotherAvatarInfo =>
      'Erzeugt einen neuen Schlüssel. Geht, bis du eine Gruppe erstellst oder einer beitrittst.';

  @override
  String get identityRerollNotPossible =>
      'Geht nicht mehr, weil du schon in einer Gruppe bist';

  @override
  String get identityPreparing => 'Wird vorbereitet…';

  @override
  String get identityEncrypting => 'Wird verschlüsselt…';

  @override
  String get identityDecrypting => 'Wird entschlüsselt…';

  @override
  String get identityWarningSealed =>
      'Wer diesen Code und deine Passphrase hat, kann in all deinen Gruppen als du auftreten. Nutze Teili nach dem Umzug nicht mehr auf diesem Handy und lösch die App. Dieselbe Identität auf zwei Handys gleichzeitig führt zu Konflikten.';

  @override
  String get identityWarningOpen =>
      'Dieser Code hat keine Passphrase. Wer ihn sieht, kann in all deinen Gruppen als du auftreten. Zeig ihn nur deinem neuen Handy. Schick ihn nicht über einen Chat und mach keinen Screenshot davon. Nutze Teili nach dem Umzug nicht mehr auf diesem Handy und lösch die App. Dieselbe Identität auf zwei Handys gleichzeitig führt zu Konflikten.';

  @override
  String get identityCopyCode => 'Code kopieren';

  @override
  String identityMoveGroups(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'deine $count Gruppen',
      one: 'deine Gruppe',
    );
    return '$_temp0';
  }

  @override
  String identityMoveExplanationOpen(String groups) {
    return 'Installiere Teili auf dem neuen Handy, tippe auf „Vom alten Handy übernehmen“ und scanne diesen Code oder füge ihn ein. Dein Avatar, dein Name und $groups kommen mit. Die Rechnungen kommen von den anderen Mitgliedern und den Relays.';
  }

  @override
  String identityMoveExplanationSealed(String groups) {
    return 'Installiere Teili auf dem neuen Handy, tippe auf „Vom alten Handy übernehmen“, scanne diesen Code oder füge ihn ein und gib dann deine Passphrase ein. Dein Avatar, dein Name und $groups kommen mit. Die Rechnungen kommen von den anderen Mitgliedern und den Relays.';
  }

  @override
  String get identityScanFromOldPhone => 'Code vom alten Handy scannen';

  @override
  String get identityPasteCode => 'Code einfügen';

  @override
  String get identityPasteFromOldPhone => 'Code vom alten Handy einfügen';

  @override
  String get identityScanCode => 'Code scannen';

  @override
  String get identityNotMoveCode => 'Das ist kein Teili-Umzugscode';

  @override
  String get identityCodeDamaged =>
      'Der Code ist unvollständig oder beschädigt';

  @override
  String get identityWrongPassphrase =>
      'Falsche Passphrase, oder der Code ist unvollständig';

  @override
  String get identityWelcomeBack => 'Willkommen zurück';

  @override
  String get identityWelcomeBackGroups =>
      'Willkommen zurück. Deine Gruppen füllen sich beim nächsten Sync.';

  @override
  String passphraseMinLength(int count) {
    return 'Mindestens $count Zeichen';
  }

  @override
  String get passphraseMismatch => 'Die beiden Eingaben stimmen nicht überein';

  @override
  String get passphraseOptionalTitle => 'Passphrase (optional)';

  @override
  String get passphrase => 'Passphrase';

  @override
  String get passphraseInfo =>
      'Wenn du eine festlegst, brauchst du sie auf dem neuen Handy. Ohne Passphrase kann jeder, der den Code sieht, als du auftreten.';

  @override
  String get passphraseAgain => 'Passphrase wiederholen';

  @override
  String get passphraseNone => 'Ohne Passphrase';

  @override
  String get earlierNewMember => 'Das neue Mitglied';

  @override
  String earlierJoinedTitle(String name) {
    return '$name ist beigetreten. Frühere Rechnungen teilen?';
  }

  @override
  String earlierAddTitle(String name) {
    return '$name zu früheren Rechnungen hinzufügen?';
  }

  @override
  String earlierText(String name) {
    return 'Diese Rechnungen wurden hinzugefügt, bevor $name beigetreten ist. Angehakte Rechnungen werden neu aufgeteilt, sodass $name mitzahlt.';
  }

  @override
  String earlierBillLine(String amount, String split) {
    return '$amount · $split';
  }

  @override
  String get earlierKeep => 'So lassen';

  @override
  String earlierInclude(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'In $count Rechnungen aufnehmen',
      one: 'In 1 Rechnung aufnehmen',
    );
    return '$_temp0';
  }

  @override
  String get pasteNotValidLink => 'Kein gültiger Link';

  @override
  String scanCameraUnavailable(String error) {
    return 'Kamera nicht verfügbar: $error';
  }

  @override
  String get qrCopyAsLink => 'Als Link kopieren';

  @override
  String get qrShareLink => 'Link teilen';

  @override
  String joinProgressTitle(String name) {
    return '$name beitreten';
  }

  @override
  String get joinStepStart => 'Beitritt wird vorbereitet.';

  @override
  String get joinStepNearby => 'Suche das einladende Handy in der Nähe.';

  @override
  String get joinStepRelays => 'Hole die Rechnungen von den Relays.';

  @override
  String get joinSlow =>
      'Das dauert etwas. Die Gruppe ist schon hinzugefügt und füllt sich, sobald ein anderes Mitglied online ist.';

  @override
  String get joinInBackground => 'Weiter';

  @override
  String joinAskTitle(String name) {
    return 'Gruppe $name beitreten?';
  }

  @override
  String get joinAskText =>
      'Die Mitglieder dieser Gruppe sehen deinen Namen und, falls angegeben, deine Lightning-Adresse. Tritt nur Gruppen von Leuten bei, die du kennst.';

  @override
  String get joinAskConfirm => 'Beitreten';

  @override
  String get joinBusy =>
      'Teili tritt gerade noch einer Gruppe bei. Tippe danach noch einmal auf den Link.';

  @override
  String get joinSlowHandover =>
      'Das dauert etwas. Lass Teili offen, bis es fertig ist. Wenn du es schließt, nutze den Code später noch einmal.';

  @override
  String qrTooLong(String label) {
    return 'Zu lang für einen QR-Code. Nutze stattdessen unten „$label“.';
  }

  @override
  String get lightningRemoved => 'Lightning-Adresse entfernt';

  @override
  String lightningGroupsNowShow(String address) {
    return 'Deine Gruppen zeigen jetzt $address';
  }

  @override
  String get lightningNotFound =>
      'Darin ist keine Lightning-Adresse und keine LNURL';

  @override
  String get lightningNotPayRequest =>
      'Diese LNURL ist nicht zum Empfangen von Zahlungen da (vielleicht zum Abheben oder Anmelden). Nimm die Empfangs-LNURL oder Lightning-Adresse deiner Wallet.';

  @override
  String get lightningUnreachable =>
      'Diese LNURL ließ sich nicht prüfen. Prüf die Verbindung und versuch es noch einmal.';

  @override
  String get lightningScanTitle => 'Lightning-Adresse oder LNURL scannen';

  @override
  String get lightningDialogText =>
      'Optional. Wer dir Geld schuldet, kann es dir dann mit jeder Lightning-Wallet zurückzahlen. Gib eine Lightning-Adresse (name@domain) oder eine LNURL-pay ein. Leer lassen, um sie zu entfernen.';

  @override
  String get lightningFormatHint => 'Sieht aus wie name@domain oder LNURL1…';

  @override
  String get lightningAskingInvoice => 'Rechnung wird angefordert…';

  @override
  String lightningPayTitle(String name, String amount) {
    return '$name $amount zahlen';
  }

  @override
  String lightningPayEstimate(String sats, String amount, String address) {
    return 'Etwa $sats Sats zum aktuellen Kurs. Das ist eine Schätzung. Der Wechselkurs schwankt, deshalb kann es leicht von $amount abweichen.\n\nDeine Wallet öffnet sich mit der Lightning-Rechnung für $address.';
  }

  @override
  String lightningPayNoInvoice(String address, String amount) {
    return 'Teili konnte keine Lightning-Rechnung mit Betrag bekommen. Deine Wallet öffnet sich mit $address. Gib den Betrag dort ein, $amount in Sats.';
  }

  @override
  String get lightningOpenWallet => 'Wallet öffnen';

  @override
  String get lightningInvoiceCopied =>
      'Es wurde keine Lightning-Wallet gefunden, deshalb wurde die Lightning-Rechnung kopiert. Füge sie zum Bezahlen in eine Wallet ein.';

  @override
  String lightningAddressCopied(String amount) {
    return 'Es wurde keine Lightning-Wallet gefunden, deshalb wurde die Adresse bzw. LNURL kopiert. Zahl $amount aus einer Wallet daran.';
  }

  @override
  String get lightningDidPay => 'Hat die Zahlung geklappt?';

  @override
  String lightningDidPayText(String name, String amount) {
    return 'Wenn ja, hält Teili fest, dass du $name $amount gezahlt hast. Die Salden ändern sich dann für alle in der Gruppe.';
  }

  @override
  String get lightningYesPaid => 'Ja, bezahlt';

  @override
  String lightningRecorded(String name, String amount) {
    return 'Festgehalten, dass du $name $amount gezahlt hast';
  }

  @override
  String activityCreatedGroup(String who) {
    return '$who hat die Gruppe erstellt';
  }

  @override
  String activityRenamedGroup(String who) {
    return '$who hat die Gruppe umbenannt';
  }

  @override
  String activityJoined(String who) {
    return '$who ist beigetreten';
  }

  @override
  String activityJoinedInvited(String who, String inviter) {
    return '$who ist beigetreten, eingeladen von $inviter';
  }

  @override
  String activityChangedName(String who) {
    return '$who hat den Namen geändert';
  }

  @override
  String activityRemovedLightning(String who) {
    return '$who hat die Lightning-Adresse entfernt';
  }

  @override
  String activitySetLightning(String who, String address) {
    return '$who hat die Lightning-Adresse auf $address gesetzt';
  }

  @override
  String activityLeft(String who) {
    return '$who ist ausgetreten';
  }

  @override
  String activitySyncWlan(String who) {
    return '$who hat den Sync auf Nur WLAN gestellt';
  }

  @override
  String activitySyncNostr(String who) {
    return '$who hat den Sync auf Nostr Relay gestellt';
  }

  @override
  String activityPaid(String from, String to, String amount) {
    return '$from hat $to $amount gezahlt';
  }

  @override
  String activityAdded(String who, String title, String amount) {
    return '$who hat $title hinzugefügt ($amount)';
  }

  @override
  String activityDeleted(String who, String title, String amount) {
    return '$who hat $title gelöscht ($amount)';
  }

  @override
  String activityEdited(String who, String title) {
    return '$who hat $title bearbeitet';
  }

  @override
  String activityEditedChanges(String who, String title, String changes) {
    return '$who hat $title bearbeitet: $changes';
  }

  @override
  String changeRenamedFrom(String title) {
    return 'umbenannt von $title';
  }

  @override
  String changeAmount(String from, String to) {
    return 'Betrag $from auf $to';
  }

  @override
  String changePaidBy(String name) {
    return 'bezahlt von $name';
  }

  @override
  String changeAdded(String names) {
    return '$names hinzugefügt';
  }

  @override
  String changeRemoved(String names) {
    return '$names entfernt';
  }

  @override
  String get changeSplitEqually => 'gleich aufgeteilt';

  @override
  String get changeSplitByPercentage => 'nach Prozent aufgeteilt';

  @override
  String get changeNewPercentages => 'neue Prozentsätze';

  @override
  String changeDate(String day) {
    return 'Datum $day';
  }

  @override
  String get newsChannelName => 'Neue Rechnungen';

  @override
  String get newsChannelDescription =>
      'Rechnungen und Mitglieder, die andere hinzugefügt haben';

  @override
  String newsAdded(String who, String title) {
    return '$who hat $title hinzugefügt';
  }

  @override
  String newsAddedAmount(String who, String title, String amount) {
    return '$who hat $title hinzugefügt ($amount)';
  }

  @override
  String get newsABill => 'eine Rechnung';

  @override
  String newsChangedBill(String who) {
    return '$who hat eine Rechnung geändert';
  }

  @override
  String newsDeletedBill(String who) {
    return '$who hat eine Rechnung gelöscht';
  }

  @override
  String newsChanges(int count, String lines) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Änderungen: $lines',
    );
    return '$_temp0';
  }

  @override
  String get paymentTitle => 'Zahlung erfassen';

  @override
  String get paymentEditTitle => 'Zahlung bearbeiten';

  @override
  String get paymentFrom => 'Bezahlt von';

  @override
  String get paymentTo => 'Bezahlt an';

  @override
  String get paymentDate => 'Datum der Zahlung';

  @override
  String get paymentEnterAmount => 'Gib einen Betrag ein';

  @override
  String get paymentSameMember => 'Wähle zwei verschiedene Mitglieder';

  @override
  String paymentRestOpen(String amount) {
    return '$amount bleiben offen';
  }

  @override
  String get balancesPay => 'Bezahlen';

  @override
  String get billSettledUp => 'Quitt';

  @override
  String get billPartialPayment => 'Teilzahlung';

  @override
  String get billPayment => 'Zahlung';

  @override
  String billStillOpen(String amount) {
    return '$amount noch offen';
  }

  @override
  String billSettlementLine(String from, String to, String title) {
    return '$from → $to · $title';
  }

  @override
  String get homeSettledUp => 'Quitt';

  @override
  String billSettlementPair(String from, String to) {
    return '$from → $to';
  }

  @override
  String paymentCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Zahlungen',
      one: '1 Zahlung',
    );
    return '$_temp0';
  }

  @override
  String membersManagedBy(String names) {
    return 'Verwaltet von $names';
  }

  @override
  String get membersAddManaged => 'Jemanden ohne App hinzufügen';

  @override
  String get managedAddExplanation =>
      'Zum Beispiel ein Kind oder Großeltern. Du trägst ihre Rechnungen und Zahlungen für sie ein. Sobald sie Teili haben, kannst du ihnen ihren Platz übergeben.';

  @override
  String get managedNameLabel => 'Name';

  @override
  String get managedAdd => 'Hinzufügen';

  @override
  String get managedRename => 'Namen ändern';

  @override
  String managedAddGuardian(String name) {
    return 'Jemanden $name mitverwalten lassen';
  }

  @override
  String managedPickGuardian(String name) {
    return 'Wer soll $name mitverwalten?';
  }

  @override
  String managedNoOneToAdd(String name) {
    return 'Alle in der Gruppe verwalten $name schon.';
  }

  @override
  String managedStepDown(String name) {
    return '$name nicht mehr verwalten';
  }

  @override
  String managedLastGuardian(String name) {
    return 'Nur du verwaltest $name. Lass erst jemand anderen $name mitverwalten, bevor du aufhörst.';
  }

  @override
  String managedHandOver(String name) {
    return 'An $name übergeben';
  }

  @override
  String managedHandoverExplanation(String name) {
    return 'Sobald $name Teili hat, tippt $name auf Gruppe beitreten und scannt diesen Code oder tippt auf den Link, den du teilst. So tritt $name mit dem eigenen Handy bei und übernimmt Rechnungen und Kontostand. Der Code funktioniert nur einmal und gilt nicht mehr, sobald du einen neuen zeigst. Zeig ihn also nur $name.';
  }

  @override
  String claimTitle(String name) {
    return 'Den Platz von $name übernehmen?';
  }

  @override
  String claimExplanation(String group, String name) {
    return 'Du trittst $group mit diesem Handy bei und übernimmst die Rechnungen und den Kontostand von $name.';
  }

  @override
  String claimKeepName(String name) {
    return 'Den Namen $name behalten';
  }

  @override
  String get claimConfirm => 'Übernehmen';

  @override
  String get claimAlreadyMember =>
      'Du bist oder warst schon in dieser Gruppe und kannst darin keinen anderen Platz übernehmen.';

  @override
  String get claimTaken => 'Dieser Platz wurde schon übernommen.';

  @override
  String get claimCodeInvalid =>
      'Dieser Code gilt nicht mehr. Bitte um einen neuen.';

  @override
  String get claimPending =>
      'Die Übernahme ist fertig, sobald du dich mit einem Mitglied synchronisierst.';

  @override
  String claimDone(String name) {
    return 'Du hast den Platz von $name übernommen.';
  }

  @override
  String activityAddedManaged(String who, String name) {
    return '$who hat $name ohne App hinzugefügt';
  }

  @override
  String activityRenamedManaged(String who, String name) {
    return '$who hat $name umbenannt';
  }

  @override
  String activityGuardianAdded(String who, String guardian, String name) {
    return '$who lässt $guardian $name mitverwalten';
  }

  @override
  String activityGuardianRemoved(String who, String name) {
    return '$who verwaltet $name nicht mehr';
  }

  @override
  String activityHandover(String who, String name) {
    return '$who hat $name einen Übergabe-Code gezeigt';
  }

  @override
  String activityClaimed(String who) {
    return '$who nutzt Teili jetzt auf dem eigenen Handy';
  }

  @override
  String activityCategoryAdded(String who, String name) {
    return '$who hat die Kategorie $name angelegt';
  }

  @override
  String activityCategoryRenamed(String who, String from, String to) {
    return '$who hat die Kategorie $from in $to umbenannt';
  }

  @override
  String get changeNoCategory => 'keine Kategorie';

  @override
  String changeCategory(String name) {
    return 'Kategorie $name';
  }

  @override
  String get expenseCategory => 'Kategorie (optional)';

  @override
  String categoryAdd(String name) {
    return 'Kategorie „$name“ hinzufügen';
  }

  @override
  String get categoryClear => 'Kategorie entfernen';

  @override
  String get groupCategories => 'Kategorien';

  @override
  String get categoriesEmpty =>
      'Noch keine Kategorien. Leg eine mit + an oder beim Hinzufügen einer Rechnung.';

  @override
  String get categoryRename => 'Kategorie umbenennen';

  @override
  String get categoryMergeTitle => 'Kategorien zusammenführen?';

  @override
  String categoryMergeText(String name) {
    return 'Es gibt schon die Kategorie $name. Die Rechnungen beider Kategorien stehen dann unter $name.';
  }

  @override
  String get categoryMerge => 'Zusammenführen';

  @override
  String get billsSearch => 'Rechnungen durchsuchen';

  @override
  String get billsSearchHint => 'Beschreibung, Person, Kategorie oder Betrag';

  @override
  String get billsAllCategories => 'Alle Kategorien';

  @override
  String get billsNoMatch => 'Keine Rechnung passt zu deiner Suche.';

  @override
  String get billsSearchClose => 'Suche schließen';

  @override
  String managedRemoveGuardian(String name) {
    return 'Jemanden $name nicht mehr verwalten lassen';
  }

  @override
  String managedPickRemove(String name) {
    return 'Wer soll $name nicht mehr verwalten?';
  }

  @override
  String managedRemoveTitle(String guardian, String name) {
    return '$guardian soll $name nicht mehr verwalten?';
  }

  @override
  String managedRemoveText(String guardian, String name) {
    return '$guardian bleibt in der Gruppe und alle Rechnungen bleiben, wie sie sind. $guardian kann $name dann nur nicht mehr ändern oder übergeben.';
  }

  @override
  String get managedRemoveConfirm => 'Entfernen';

  @override
  String activityGuardianRemovedBy(String who, String guardian, String name) {
    return '$who lässt $guardian $name nicht mehr verwalten';
  }

  @override
  String newsGuardianAdded(String who, String name) {
    return '$who lässt dich $name mitverwalten';
  }

  @override
  String newsGuardianRemoved(String who, String name) {
    return '$who lässt dich $name nicht mehr verwalten';
  }

  @override
  String get receiptScan => 'Beleg scannen';

  @override
  String get receiptTakePhoto => 'Foto aufnehmen';

  @override
  String get receiptFromGallery => 'Aus der Galerie wählen';

  @override
  String get receiptReading => 'Der Beleg wird auf diesem Handy gelesen';

  @override
  String get receiptFilled =>
      'Aus dem Beleg übernommen. Bitte vor dem Speichern prüfen.';

  @override
  String get receiptNoTotal =>
      'Auf diesem Beleg war keine Summe zu finden. Versuch ein schärferes Foto, auf dem der ganze Beleg zu sehen ist.';

  @override
  String get receiptCheck => 'Aus dem Beleg, bitte prüfen';

  @override
  String get receiptNoCamera =>
      'Teili kann die Kamera nicht nutzen. Du kannst sie in den Android-Einstellungen erlauben.';

  @override
  String get homeAboutTeili => 'Über Teili';

  @override
  String activityCategoryRemoved(String who, String name) {
    return '$who hat die Kategorie $name entfernt';
  }

  @override
  String get categoryNew => 'Kategorie anlegen';

  @override
  String get categoryName => 'Name';

  @override
  String categoryExists(String name) {
    return 'Es gibt schon die Kategorie $name.';
  }

  @override
  String categoryActions(String name) {
    return 'Mehr zu $name';
  }

  @override
  String get categoryRenameAction => 'Umbenennen';

  @override
  String get categoryMergeInto => 'Zusammenführen mit…';

  @override
  String categoryMergePick(String name) {
    return '$name zusammenführen mit';
  }

  @override
  String categoryMergeMoves(int count, String name, String target) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Rechnungen wandern von $name zu $target.',
      one: '1 Rechnung wandert von $name zu $target.',
      zero: '$name hat keine Rechnungen. Die Kategorie geht in $target auf.',
    );
    return '$_temp0';
  }

  @override
  String get categoryRemove => 'Entfernen';

  @override
  String categoryRemoveTitle(String name) {
    return '$name entfernen?';
  }

  @override
  String categoryRemoveText(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Die $count Rechnungen darin bleiben, nur ohne Kategorie.',
      one: 'Die 1 Rechnung darin bleibt, nur ohne Kategorie.',
      zero: 'Keine Rechnung steht unter dieser Kategorie.',
    );
    return '$_temp0';
  }

  @override
  String get receiptFromPdf => 'PDF auswählen';

  @override
  String get receiptPdfLocked =>
      'Diese PDF ist mit einem Passwort geschützt, darum kann Teili sie nicht lesen.';

  @override
  String get receiptPdfBroken =>
      'Teili kann diese PDF nicht öffnen. Vielleicht ist sie beschädigt.';

  @override
  String get receiptNoPicker =>
      'Auf diesem Handy wurde keine App gefunden, um eine PDF auszuwählen.';

  @override
  String activityGroupStyled(String who) {
    return '$who hat das Aussehen der Gruppe geändert';
  }

  @override
  String activityGroupPictureSet(String who) {
    return '$who hat das Gruppenbild geändert';
  }

  @override
  String activityGroupPictureRemoved(String who) {
    return '$who hat das Gruppenbild entfernt';
  }

  @override
  String get groupColorBlue => 'Blau';

  @override
  String get groupColorTeal => 'Türkis';

  @override
  String get groupColorGreen => 'Grün';

  @override
  String get groupColorAmber => 'Gelb';

  @override
  String get groupColorOrange => 'Orange';

  @override
  String get groupColorRed => 'Koralle';

  @override
  String get groupColorPink => 'Rosa';

  @override
  String get groupColorPurple => 'Lila';

  @override
  String get groupColorMint => 'Mint';

  @override
  String get groupColorSky => 'Himmelblau';

  @override
  String get groupColorSlate => 'Schiefer';

  @override
  String get groupColorPlum => 'Pflaume';

  @override
  String get groupColorSand => 'Sand';

  @override
  String get groupColorLime => 'Limette';

  @override
  String get groupLook => 'Aussehen und Bild';

  @override
  String get groupLookColor => 'Farbe';

  @override
  String get groupLookIcon => 'Symbol';

  @override
  String get groupLookColorAuto => 'Automatische Farbe';

  @override
  String get groupIconAutomatic => 'Automatisch';

  @override
  String groupIconAutomaticNow(String icon) {
    return 'Passt zum Gruppennamen, gerade $icon';
  }

  @override
  String get groupIconChoose => 'Symbol wählen';

  @override
  String get groupIconSearch => 'Auf Deutsch oder Englisch suchen';

  @override
  String get groupIconSearchClear => 'Suche leeren';

  @override
  String groupIconNoneFound(String query) {
    return 'Kein Symbol für „$query“ gefunden. Versuch ein anderes Wort auf Deutsch oder Englisch.';
  }

  @override
  String groupIconResults(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Symbole',
      one: '1 Symbol',
    );
    return '$_temp0';
  }

  @override
  String get iconSectionTravel => 'Reisen und Orte';

  @override
  String get iconSectionHome => 'Zuhause';

  @override
  String get iconSectionFood => 'Essen und Trinken';

  @override
  String get iconSectionSports => 'Sport';

  @override
  String get iconSectionHobbies => 'Hobbys und Spiele';

  @override
  String get iconSectionNature => 'Natur und Tiere';

  @override
  String get iconSectionVehicles => 'Fahrzeuge';

  @override
  String get iconSectionEvents => 'Feste und Menschen';

  @override
  String get iconSectionWork => 'Arbeit und Schule';

  @override
  String get iconSectionHealth => 'Gesundheit und Einkauf';

  @override
  String get iconSectionMusic => 'Musik und Medien';

  @override
  String get iconSectionMore => 'Weitere';

  @override
  String get groupPicture => 'Hintergrundbild';

  @override
  String get groupPictureShared =>
      'Alle in der Gruppe sehen dieses Bild. Es wird verkleinert und verschlüsselt gesendet, wie die Rechnungen.';

  @override
  String get groupPictureTooBig =>
      'Dieses Bild ließ sich nicht klein genug machen. Bitte wähle ein anderes.';

  @override
  String get groupPictureRemove => 'Bild entfernen';

  @override
  String get groupStatTotal => 'Gesamt';

  @override
  String get groupStatToday => 'Heute';

  @override
  String get groupStatYouOwe => 'Du schuldest';

  @override
  String get groupStatOwed => 'Du bekommst';

  @override
  String get groupTabStats => 'Statistik';

  @override
  String get statsEmpty =>
      'Noch keine Rechnungen, also gibt es nichts zu zählen. Füge eine Rechnung hinzu, dann erscheinen hier ihre Zahlen.';

  @override
  String get statsBills => 'Rechnungen';

  @override
  String get statsTopDay => 'Teuerster Tag';

  @override
  String statsUnusualDates(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count Rechnungen sind mehr als 10 Jahre von heute entfernt datiert und fehlen deshalb im Diagramm, im Durchschnitt und beim teuersten Tag.',
      one: '1 Rechnung ist mehr als 10 Jahre von heute entfernt datiert und fehlt deshalb im Diagramm, im Durchschnitt und beim teuersten Tag.',
    );
    return '$_temp0';
  }

  @override
  String get statsAveragePerDay => 'Ø pro Tag';

  @override
  String get statsAveragePerDaySpoken => 'Durchschnitt pro Tag';

  @override
  String get statsAveragePerMonth => 'Ø pro Monat';

  @override
  String get statsAveragePerMonthSpoken => 'Durchschnitt pro Monat';

  @override
  String statsByDay(String currency) {
    return 'Ausgaben pro Tag in $currency';
  }

  @override
  String statsByMonth(String currency) {
    return 'Ausgaben pro Monat in $currency';
  }

  @override
  String get statsByCategory => 'Nach Kategorie';

  @override
  String get statsNoCategory => 'Ohne Kategorie';

  @override
  String get statsByPerson => 'Nach Person';

  @override
  String get statsPersonNote =>
      'Der Anteil ist, was von den Rechnungen auf jede Person entfällt. Bezahlt ist, was sie für die Gruppe ausgelegt hat.';

  @override
  String statsShare(String amount) {
    return 'Anteil $amount';
  }

  @override
  String statsPaid(String amount) {
    return 'Bezahlt $amount';
  }

  @override
  String statsBillCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Rechnungen',
      one: '1 Rechnung',
    );
    return '$_temp0';
  }

  @override
  String get homeSortGroups => 'Gruppen sortieren';

  @override
  String get homeSortLatest => 'Letzte Änderung';

  @override
  String get homeSortName => 'Name';

  @override
  String get homeSortFavorites => 'Favoriten';

  @override
  String get groupFavorite => 'Favorit';

  @override
  String get groupFavoriteAdd => 'Zu Favoriten hinzufügen';

  @override
  String get groupFavoriteRemove => 'Aus Favoriten entfernen';

  @override
  String get groupFavoriteAdded => 'Zu Favoriten hinzugefügt';

  @override
  String get groupFavoriteRemoved => 'Aus Favoriten entfernt';

  @override
  String get identityBackup => 'In einer Datei sichern';

  @override
  String get identityBackupNever => 'Noch nicht gesichert';

  @override
  String identityBackupLast(String date) {
    return 'Zuletzt gesichert am $date';
  }

  @override
  String get identityRestoreFile => 'Aus einer Datei wiederherstellen';

  @override
  String get identityRestoreFileInfo =>
      'Als das Mitglied einer Sicherung weitermachen, auch ohne das alte Handy';

  @override
  String get identityOtherPhone =>
      'Ein anderes Handy nutzt deine Identität auch';

  @override
  String get identityOtherPhoneInfo =>
      'Einträge von dir auf einem anderen Handy haben sich mit diesem überschnitten. Nutze deine Identität nur auf einem Handy, sonst können Rechnungen doppelt erscheinen. Tippe, um das auszublenden.';

  @override
  String get backupIntro =>
      'Die Datei enthält deine Identität, deine Favoriten sowie deine Gruppen mit allen Rechnungen und Bildern. Damit machst du auf einem neuen Handy weiter, auch wenn dieses verloren oder kaputt ist. Bewahre sie sicher auf, etwa auf einem USB-Stick oder in deiner Cloud. Sie liegt nur dort, wo du sie speicherst.';

  @override
  String get backupPasswordTitle => 'Passwort für die Sicherung';

  @override
  String get backupPasswordInfo =>
      'Niemand kann ein vergessenes Passwort wiederherstellen, auch Teili nicht. Wer die Datei und das Passwort hat, kann in deinen Gruppen als du auftreten.';

  @override
  String get backupPassword => 'Passwort';

  @override
  String get backupPasswordAgain => 'Dasselbe Passwort noch einmal';

  @override
  String get backupSave => 'Speichern';

  @override
  String get backupSaved => 'Sicherung gespeichert';

  @override
  String get backupSaveFailed =>
      'Die Sicherung konnte nicht gespeichert werden. Versuch einen anderen Ort.';

  @override
  String get backupWrongPassword =>
      'Falsches Passwort. Versuch es noch einmal.';

  @override
  String get backupDamaged =>
      'Diese Sicherung ist beschädigt und kann nicht gelesen werden. Es wurde nichts geändert.';

  @override
  String get backupNotBackup =>
      'Diese Datei ist keine Teili-Sicherung. Es wurde nichts geändert.';

  @override
  String get backupNewer =>
      'Diese Sicherung stammt von einer neueren Version von Teili. Aktualisiere Teili und versuch es noch einmal. Es wurde nichts geändert.';

  @override
  String get backupReadFailed =>
      'Die Datei konnte nicht gelesen werden. Es wurde nichts geändert.';

  @override
  String get backupBlocked =>
      'Auf diesem Handy gibt es schon Gruppen eines anderen Mitglieds. Die Sicherung einer anderen Person lässt sich nur vor der ersten Gruppe wiederherstellen. Es wurde nichts geändert.';

  @override
  String get backupRestoreTitle => 'Diese Sicherung wiederherstellen?';

  @override
  String backupReplaceText(String name, String groups, String date) {
    return 'Du machst als $name mit $groups aus der Sicherung vom $date weiter. Dein Avatar und dein Name auf diesem Handy werden ersetzt. Was du nach diesem Tag eingetragen hast, kommt nur zurück, wenn ein anderes Mitglied oder ein Relay es noch hat.';
  }

  @override
  String backupMergeText(String date) {
    return 'Diese Sicherung vom $date ist von dir. Gruppen und Rechnungen, die auf diesem Handy fehlen, kommen aus ihr dazu. Es wird nichts entfernt.';
  }

  @override
  String get backupRestore => 'Wiederherstellen';

  @override
  String get backupRestored => 'Sicherung wiederhergestellt';

  @override
  String get backupRestoredCatchingUp =>
      'Sicherung wiederhergestellt. Deine Gruppen gleichen sich erst mit den anderen ab, bevor du etwas ändern kannst.';

  @override
  String get groupCatchingUp =>
      'Diese Gruppe kam aus einer Sicherung zurück. Du kannst sie wieder ändern, sobald sich dieses Handy mit dem Handy eines anderen Mitglieds abgeglichen oder deine neueren Einträge auf einem Relay gefunden hat. Sonst können Rechnungen, die du nach der Sicherung eingetragen hast, mit neuen kollidieren.';

  @override
  String get groupWriteAnyway => 'Trotzdem ändern';

  @override
  String get groupWriteAnywayTitle => 'Gruppe trotzdem ändern?';

  @override
  String get groupWriteAnywayText =>
      'Seit der Wiederherstellung wurde kein Handy eines anderen Mitglieds erreicht. Hast du nach der Sicherung auf dem alten Handy Rechnungen oder Zahlungen eingetragen und ein anderes Mitglied hat sie schon, kann ein neuer Eintrag auf manchen Handys doppelt erscheinen oder einen von deinen verdecken. Mach das nur, wenn niemand sonst die Gruppe noch nutzt oder du nach der Sicherung nichts eingetragen hast.';

  @override
  String get joinCatchingUp =>
      'Diese Gruppe kam aus einer Sicherung zurück und hat noch kein anderes Mitglied erreicht. Versuch es noch einmal, wenn du in der Nähe der Person bist, die dich eingeladen hat.';

  @override
  String get backupMemory =>
      'Dieses Handy hat zu wenig freien Speicher für die Sicherung. Schließe andere Apps und versuch es noch einmal.';

  @override
  String get backupVerifyFailed =>
      'Die Sicherung ließ sich am Speicherort nicht wieder lesen und ist vielleicht unvollständig. Versuch einen anderen Ort.';

  @override
  String backupDropped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count Einträge der Sicherung hatten eine falsche Signatur und wurden ausgelassen.',
      one: '1 Eintrag der Sicherung hatte eine falsche Signatur und wurde ausgelassen.',
    );
    return '$_temp0';
  }

  @override
  String get identityRestoreUnfinished =>
      'Eine Wiederherstellung aus einer Datei wurde abgebrochen. Stelle dieselbe Datei noch einmal wieder her, um sie abzuschließen.';
}
