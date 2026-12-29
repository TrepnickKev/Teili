// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonSave => 'Save';

  @override
  String get commonContinue => 'Continue';

  @override
  String get commonCreate => 'Create';

  @override
  String get commonDelete => 'Delete';

  @override
  String get commonPaste => 'Paste';

  @override
  String get commonScanQr => 'Scan QR';

  @override
  String get commonCopied => 'Copied';

  @override
  String get commonNo => 'No';

  @override
  String get commonShow => 'Show';

  @override
  String get commonHide => 'Hide';

  @override
  String get commonSomeone => 'Someone';

  @override
  String get datePatternWeekdayDayMonth => 'EEE, d MMM';

  @override
  String get datePatternWeekdayDayMonthYear => 'EEE, d MMM y';

  @override
  String get datePatternDayMonth => 'd MMM';

  @override
  String get datePatternDayMonthYear => 'd MMM y';

  @override
  String get datePatternDay => 'd';

  @override
  String get dateToday => 'Today';

  @override
  String get dateYesterday => 'Yesterday';

  @override
  String dateRange(String first, String last) {
    return '$first – $last';
  }

  @override
  String dateWithTime(String day, String time) {
    return '$day, $time';
  }

  @override
  String get welcomeAnotherAvatar => 'Another avatar';

  @override
  String get welcomeIntro =>
      'This is you. Your avatar comes from a key created on this phone. There is no account and no server. Roll until you like it. Once you create or join a group, it stays fixed, also when you move to a new phone later.';

  @override
  String get welcomeNameLabel => 'Your name, as friends see it';

  @override
  String get restoreFromOldPhone => 'Restore from old phone';

  @override
  String get homeJoinGroup => 'Join a group';

  @override
  String get homeSettings => 'Settings';

  @override
  String get homeEmpty =>
      'No groups yet.\nCreate one, or join with an invite from a friend.\n\nGroups are stored only on their members\' phones.';

  @override
  String get groupJoining => 'Joining…';

  @override
  String get homeWaitingForSync => 'Waiting for the first sync with a member';

  @override
  String memberCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count members',
      one: '1 member',
    );
    return '$_temp0';
  }

  @override
  String billCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bills',
      one: '1 bill',
    );
    return '$_temp0';
  }

  @override
  String get homeNewGroup => 'New group';

  @override
  String get homeGroupNameLabel => 'Name (e.g. Lisbon trip, Flat)';

  @override
  String get homeCurrencyLabel => 'Currency';

  @override
  String get homeScanInviteQr => 'Scan invite QR code';

  @override
  String get homePasteInviteLink => 'Paste invite link';

  @override
  String get homeScanInvite => 'Scan invite';

  @override
  String get homeNotAnInvite => 'That is not a Teili invite';

  @override
  String get homeJoinedWaiting =>
      'Joined. The bills arrive at the next sync with a member.';

  @override
  String homeJoinedSynced(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Joined and synced $count entries.',
      one: 'Joined and synced 1 entry.',
    );
    return '$_temp0';
  }

  @override
  String get homeYourName => 'Your name';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsNotificationsDenied =>
      'Teili may not show notifications. You can allow them in the Android settings.';

  @override
  String get settingsNotifications => 'Notifications';

  @override
  String get settingsNotificationsInfo =>
      'Tells you about new bills and members while Teili is closed. Teili checks the Nostr relays about every 15 minutes. Android may wait longer to save battery. Groups set to Wi-Fi only are not checked.';

  @override
  String get settingsNotificationsAndroidOnly =>
      'Only available on Android for now.';

  @override
  String get settingsLightningAddress => 'Lightning address';

  @override
  String get settingsLightningAddressEmpty =>
      'Optional. Lets others pay you back with Lightning';

  @override
  String get settingsAbout => 'About';

  @override
  String get settingsLanguage => 'Language';

  @override
  String get settingsTheme => 'Appearance';

  @override
  String get settingsThemeSystem => 'System default';

  @override
  String get settingsThemeLight => 'Light';

  @override
  String get settingsThemeDark => 'Dark';

  @override
  String get settingsLanguageSystem => 'System default';

  @override
  String get aboutAddressCopied => 'Address copied';

  @override
  String get aboutNoWallet => 'No Lightning wallet found. Address copied.';

  @override
  String aboutVersion(String version) {
    return 'Version $version';
  }

  @override
  String get aboutLicense => 'Licensed under the GNU GPL v3';

  @override
  String get aboutDescription =>
      'Teili splits bills within a group. Each group lives only on its members\' phones and syncs directly between them, or through Nostr relays that only see encrypted data. There is no account and no Teili server. Once every member deletes a group, it is gone.';

  @override
  String get aboutLicenses => 'Open-source licenses';

  @override
  String get aboutSupport => 'Support development';

  @override
  String get aboutSupportText =>
      'Teili is built and maintained in spare time. If it makes splitting bills with friends easier, consider tossing a few sats via Lightning or Bitcoin. Every bit keeps the project alive. Thank you! Reporting bugs or feature requests on GitHub is just as welcome.';

  @override
  String get aboutDonate => 'Donate via Lightning or Bitcoin';

  @override
  String get aboutNoBrowser => 'No browser found. Link copied.';

  @override
  String get aboutContributeOnGithub => 'Contribute on GitHub';

  @override
  String get aboutCopyAddress => 'Copy address';

  @override
  String get groupSyncNow => 'Sync now';

  @override
  String get groupSyncWithCode => 'Sync with a code';

  @override
  String get groupSyncNobody =>
      'Couldn\'t reach anyone in the group. Check the connection and try again.';

  @override
  String get groupInvite => 'Invite someone';

  @override
  String get groupSyncMode => 'Sync mode';

  @override
  String get groupDeleteFromPhone => 'Delete from this phone';

  @override
  String get groupTabBills => 'Bills';

  @override
  String get groupTabBalances => 'Balances';

  @override
  String get groupTabMembers => 'Members';

  @override
  String get groupNotJoinedYet =>
      'You can see the group after your first sync with a member.\nTap the sync button, then scan or paste their sync code.';

  @override
  String get groupAddBill => 'Add bill';

  @override
  String groupInviteTitle(String group) {
    return 'Invite to $group';
  }

  @override
  String get groupInviteExplanation =>
      'Let the new member scan this in Teili, or share the link with them. Tapping it opens Teili. Anyone with this code can join, so only share it with people you invite.\n\nOn the same Wi-Fi, their phone fetches all bills right away.';

  @override
  String get groupShowSyncCode => 'Show my sync code';

  @override
  String get groupScanSyncCode => 'Scan a member\'s sync code';

  @override
  String get groupPasteSyncLink => 'Paste a member\'s sync link';

  @override
  String groupSyncedNew(int count) {
    return 'Synced. $count new';
  }

  @override
  String get groupSyncedNothing => 'Synced. Nothing new';

  @override
  String get groupSyncNobodyWifiOnly =>
      'Couldn\'t reach anyone in the group. Check the connection, or use Sync with a code in the menu.';

  @override
  String get groupConnectWifi => 'Connect to Wi-Fi to sync nearby';

  @override
  String get groupSyncCodeTitle => 'Sync code';

  @override
  String get groupSyncCodeExplanation =>
      'Another member on the same Wi-Fi scans this to exchange all new bills both ways.';

  @override
  String get groupPasteSyncLinkTitle => 'Paste sync link';

  @override
  String get groupScanSyncCodeTitle => 'Scan sync code';

  @override
  String get groupCodeNotForGroup => 'That code is not for this group';

  @override
  String groupSyncFailed(String error) {
    return 'Sync failed: $error';
  }

  @override
  String get syncModeNostr => 'Nostr Relay';

  @override
  String get syncModeWlan => 'Wi-Fi only';

  @override
  String get syncModeNostrInfo =>
      'Members stay up to date wherever they are. Public Nostr relays pass the changes on. They only store encrypted entries that expire after 90 days and cannot read them.';

  @override
  String get syncModeWlanInfo =>
      'Nothing leaves your Wi-Fi, but phones only sync when two members have Teili open on the same network at the same time. Bills added on the go show up later. New members see nothing until they meet someone from the group. While the app is closed there are no notifications.';

  @override
  String get syncModeForEveryone =>
      'This changes the setting for every member of the group.';

  @override
  String get groupDeleteTitle => 'Delete from this phone?';

  @override
  String get groupDeleteText =>
      'The group and all its bills are removed from this phone. Other members keep their copies. Once everyone deletes it, it is gone.';

  @override
  String get billsEmpty => 'No bills yet. Tap + to add one.';

  @override
  String billSettlement(String from, String to) {
    return '$from paid $to';
  }

  @override
  String billPaidBy(String name) {
    return 'Paid by $name';
  }

  @override
  String billSplitWays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'split $count ways',
    );
    return '$_temp0';
  }

  @override
  String billForOne(String name) {
    return 'for $name';
  }

  @override
  String get billSplitByPercentage => 'split by percentage';

  @override
  String billLine(String paidBy, String split) {
    return '$paidBy · $split';
  }

  @override
  String get billSettledWithLightning => 'Settled up with Lightning';

  @override
  String billDeleteTitle(String title) {
    return 'Delete \"$title\"?';
  }

  @override
  String get balancesAllSettled => 'All settled up';

  @override
  String get balancesToSettle => 'To settle up';

  @override
  String balancesPays(String from, String to) {
    return '$from pays $to';
  }

  @override
  String get balancesPayWithLightning => 'Pay with Lightning';

  @override
  String membersYou(String name) {
    return '$name (you)';
  }

  @override
  String get membersLeft => 'Left';

  @override
  String get membersAddToEarlierBills => 'Add to earlier bills';

  @override
  String get expenseEnterDescriptionAmount =>
      'Enter a description and an amount';

  @override
  String get expenseEnterPercentages =>
      'Enter a percentage above 0 for everyone in the bill';

  @override
  String expensePercentagesWrong(String total) {
    return 'The percentages add up to $total %. They need to add up to 100 %.';
  }

  @override
  String get expenseHistory => 'History';

  @override
  String get expenseAddTitle => 'Add bill';

  @override
  String get expenseEditTitle => 'Edit bill';

  @override
  String get expenseDescription => 'Description';

  @override
  String get expenseAmount => 'Amount';

  @override
  String get expenseDate => 'Date of the bill';

  @override
  String get expensePaidBy => 'Paid by';

  @override
  String get expenseSplitEqually => 'Split equally';

  @override
  String get expenseByPercentage => 'By percentage';

  @override
  String expensePercentTotal(String total) {
    return 'Total $total % of 100 %';
  }

  @override
  String get expenseSplitHow => 'Split';

  @override
  String get expenseSplitUnequally => 'Split unequally';

  @override
  String get expenseByShares => 'By shares';

  @override
  String get expenseEnterAmountFirst => 'Enter the amount first';

  @override
  String get expenseEnterAmounts =>
      'Enter an amount above 0 for everyone in the bill';

  @override
  String get expenseExactDone => 'Adds up to the amount';

  @override
  String expenseExactLeft(String amount) {
    return '$amount still to split';
  }

  @override
  String expenseExactOver(String amount) {
    return '$amount too much';
  }

  @override
  String get expenseEnterShares =>
      'Enter a share above 0 for everyone in the bill';

  @override
  String expenseSharesTotal(String total) {
    return 'Total $total';
  }

  @override
  String get billSplitUnequally => 'split unequally';

  @override
  String get billSplitByShares => 'split by shares';

  @override
  String get changeSplitUnequally => 'split unequally';

  @override
  String get changeSplitByShares => 'split by shares';

  @override
  String get changeNewAmounts => 'new amounts';

  @override
  String get changeNewShares => 'new shares';

  @override
  String get identityTitle => 'Your identity';

  @override
  String get identityIntro =>
      'Your avatar and member id come from a key that exists only on this phone. To keep them on a new phone, move them with a code, optionally protected by a passphrase. Your groups come along too.';

  @override
  String get identityMove => 'Move to a new phone';

  @override
  String get identityMoveInfo => 'Shows a code to scan on the new phone';

  @override
  String get identityRestoreInfo =>
      'Continue as the member you were on your old phone';

  @override
  String get identityRestoreNotPossible =>
      'Only possible before this phone has any group';

  @override
  String get identityAnotherAvatarInfo =>
      'Rolls a new key. Possible until you create or join a group.';

  @override
  String get identityRerollNotPossible =>
      'Not possible any more, because you are in a group';

  @override
  String get identityPreparing => 'Preparing…';

  @override
  String get identityEncrypting => 'Encrypting…';

  @override
  String get identityDecrypting => 'Decrypting…';

  @override
  String get identityWarningSealed =>
      'Anyone with this code and your passphrase can act as you in all your groups. After moving, stop using Teili on this phone and delete the app. The same identity on two phones at once causes conflicts.';

  @override
  String get identityWarningOpen =>
      'This code has no passphrase, so anyone who sees it can act as you in all your groups. Only show it to your new phone. Do not send it through a chat and do not take a screenshot of it. After moving, stop using Teili on this phone and delete the app. The same identity on two phones at once causes conflicts.';

  @override
  String get identityCopyCode => 'Copy code';

  @override
  String identityMoveGroups(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'your $count groups',
      one: 'your group',
    );
    return '$_temp0';
  }

  @override
  String identityMoveExplanationOpen(String groups) {
    return 'On the new phone, install Teili, tap \"Restore from old phone\" and scan this code or paste it. Your avatar, your name and $groups come along. The bills arrive from the other members and the relays.';
  }

  @override
  String identityMoveExplanationSealed(String groups) {
    return 'On the new phone, install Teili, tap \"Restore from old phone\" and scan this code or paste it, then enter your passphrase. Your avatar, your name and $groups come along. The bills arrive from the other members and the relays.';
  }

  @override
  String get identityScanFromOldPhone => 'Scan code from old phone';

  @override
  String get identityPasteCode => 'Paste code';

  @override
  String get identityPasteFromOldPhone => 'Paste code from old phone';

  @override
  String get identityScanCode => 'Scan code';

  @override
  String get identityNotMoveCode => 'That is not a Teili move code';

  @override
  String get identityCodeDamaged => 'The code is incomplete or damaged';

  @override
  String get identityWrongPassphrase =>
      'Wrong passphrase, or the code is incomplete';

  @override
  String get identityWelcomeBack => 'Welcome back';

  @override
  String get identityWelcomeBackGroups =>
      'Welcome back. Your groups fill in at the next sync.';

  @override
  String passphraseMinLength(int count) {
    return 'At least $count characters';
  }

  @override
  String get passphraseMismatch => 'The two entries differ';

  @override
  String get passphraseOptionalTitle => 'Passphrase (optional)';

  @override
  String get passphrase => 'Passphrase';

  @override
  String get passphraseInfo =>
      'If you set one, you need it on the new phone. Without one, anyone who sees the code can act as you.';

  @override
  String get passphraseAgain => 'Same passphrase again';

  @override
  String get passphraseNone => 'Without passphrase';

  @override
  String get earlierNewMember => 'The new member';

  @override
  String earlierJoinedTitle(String name) {
    return '$name joined. Share earlier bills?';
  }

  @override
  String earlierAddTitle(String name) {
    return 'Add $name to earlier bills?';
  }

  @override
  String earlierText(String name) {
    return 'These bills were added before $name joined. Ticked bills are split again to include them.';
  }

  @override
  String earlierBillLine(String amount, String split) {
    return '$amount · $split';
  }

  @override
  String get earlierKeep => 'Keep as is';

  @override
  String earlierInclude(int count) {
    return 'Include in $count';
  }

  @override
  String get pasteNotValidLink => 'Not a valid link';

  @override
  String scanCameraUnavailable(String error) {
    return 'Camera unavailable: $error';
  }

  @override
  String get qrCopyAsLink => 'Copy as link';

  @override
  String get qrShareLink => 'Share link';

  @override
  String joinProgressTitle(String name) {
    return 'Joining $name';
  }

  @override
  String get joinStepStart => 'Getting ready to join.';

  @override
  String get joinStepNearby => 'Looking for the inviting phone nearby.';

  @override
  String get joinStepRelays => 'Fetching the bills from the relays.';

  @override
  String get joinSlow =>
      'This is taking a while. The group is already added and fills in as soon as another member is online.';

  @override
  String get joinInBackground => 'Continue';

  @override
  String joinAskTitle(String name) {
    return 'Join $name?';
  }

  @override
  String get joinAskText =>
      'The members of this group see your name and, if you set one, your Lightning address. Only join groups of people you know.';

  @override
  String get joinAskConfirm => 'Join';

  @override
  String get joinBusy =>
      'Teili is still joining a group. Tap the link again once it is done.';

  @override
  String get joinSlowHandover =>
      'This is taking a while. Keep Teili open until it is done. If you close it, use the code again later.';

  @override
  String qrTooLong(String label) {
    return 'Too long for a QR code. Use \"$label\" below instead.';
  }

  @override
  String get lightningRemoved => 'Lightning address removed';

  @override
  String lightningGroupsNowShow(String address) {
    return 'Your groups now show $address';
  }

  @override
  String get lightningNotFound => 'No Lightning address or LNURL found in it';

  @override
  String get lightningNotPayRequest =>
      'This LNURL is not for receiving payments (it may be for withdrawing or logging in). Use the receive LNURL or Lightning address of your wallet.';

  @override
  String get lightningUnreachable =>
      'Could not check this LNURL. Check the connection and try again.';

  @override
  String get lightningScanTitle => 'Scan Lightning address or LNURL';

  @override
  String get lightningDialogText =>
      'Optional. Members who owe you money can then pay you back with any Lightning wallet. Enter a Lightning address (name@domain) or an LNURL-pay. Leave empty to remove it.';

  @override
  String get lightningFormatHint => 'Looks like name@domain or LNURL1…';

  @override
  String get lightningAskingInvoice => 'Asking for an invoice…';

  @override
  String lightningPayTitle(String name, String amount) {
    return 'Pay $name $amount';
  }

  @override
  String lightningPayEstimate(String sats, String amount, String address) {
    return 'About $sats sats at the current rate. That is an estimate. The exchange rate moves, so it can differ slightly from $amount.\n\nYour wallet opens with the invoice for $address.';
  }

  @override
  String lightningPayNoInvoice(String address, String amount) {
    return 'Teili could not get an invoice with the amount. Your wallet opens with $address. Enter the amount there, $amount in sats.';
  }

  @override
  String get lightningOpenWallet => 'Open wallet';

  @override
  String get lightningInvoiceCopied =>
      'No Lightning wallet was found, so the invoice was copied. Paste it into a wallet to pay.';

  @override
  String lightningAddressCopied(String amount) {
    return 'No Lightning wallet was found, so the address or LNURL was copied. Pay $amount to it from a wallet.';
  }

  @override
  String get lightningDidPay => 'Did the payment go through?';

  @override
  String lightningDidPayText(String name, String amount) {
    return 'If yes, Teili records that you paid $name $amount. The balances then update for everyone in the group.';
  }

  @override
  String get lightningYesPaid => 'Yes, paid';

  @override
  String lightningRecorded(String name, String amount) {
    return 'Recorded that you paid $name $amount';
  }

  @override
  String activityCreatedGroup(String who) {
    return '$who created the group';
  }

  @override
  String activityRenamedGroup(String who) {
    return '$who renamed the group';
  }

  @override
  String activityJoined(String who) {
    return '$who joined';
  }

  @override
  String activityJoinedInvited(String who, String inviter) {
    return '$who joined, invited by $inviter';
  }

  @override
  String activityChangedName(String who) {
    return '$who changed their name';
  }

  @override
  String activityRemovedLightning(String who) {
    return '$who removed their Lightning address';
  }

  @override
  String activitySetLightning(String who, String address) {
    return '$who set their Lightning address to $address';
  }

  @override
  String activityLeft(String who) {
    return '$who left';
  }

  @override
  String activitySyncWlan(String who) {
    return '$who set sync to Wi-Fi only';
  }

  @override
  String activitySyncNostr(String who) {
    return '$who set sync to Nostr Relay';
  }

  @override
  String activityPaid(String from, String to, String amount) {
    return '$from paid $to $amount';
  }

  @override
  String activityAdded(String who, String title, String amount) {
    return '$who added $title ($amount)';
  }

  @override
  String activityDeleted(String who, String title, String amount) {
    return '$who deleted $title ($amount)';
  }

  @override
  String activityEdited(String who, String title) {
    return '$who edited $title';
  }

  @override
  String activityEditedChanges(String who, String title, String changes) {
    return '$who edited $title: $changes';
  }

  @override
  String changeRenamedFrom(String title) {
    return 'renamed from $title';
  }

  @override
  String changeAmount(String from, String to) {
    return 'amount $from to $to';
  }

  @override
  String changePaidBy(String name) {
    return 'paid by $name';
  }

  @override
  String changeAdded(String names) {
    return 'added $names';
  }

  @override
  String changeRemoved(String names) {
    return 'removed $names';
  }

  @override
  String get changeSplitEqually => 'split equally';

  @override
  String get changeSplitByPercentage => 'split by percentage';

  @override
  String get changeNewPercentages => 'new percentages';

  @override
  String changeDate(String day) {
    return 'date $day';
  }

  @override
  String get newsChannelName => 'New bills';

  @override
  String get newsChannelDescription => 'Bills and members added by others';

  @override
  String newsAdded(String who, String title) {
    return '$who added $title';
  }

  @override
  String newsAddedAmount(String who, String title, String amount) {
    return '$who added $title ($amount)';
  }

  @override
  String get newsABill => 'a bill';

  @override
  String newsChangedBill(String who) {
    return '$who changed a bill';
  }

  @override
  String newsDeletedBill(String who) {
    return '$who deleted a bill';
  }

  @override
  String newsChanges(int count, String lines) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes: $lines',
    );
    return '$_temp0';
  }

  @override
  String get paymentTitle => 'Record payment';

  @override
  String get paymentEditTitle => 'Edit payment';

  @override
  String get paymentFrom => 'Paid by';

  @override
  String get paymentTo => 'Paid to';

  @override
  String get paymentDate => 'Date of the payment';

  @override
  String get paymentEnterAmount => 'Enter an amount';

  @override
  String get paymentSameMember => 'Choose two different members';

  @override
  String paymentRestOpen(String amount) {
    return '$amount stays open';
  }

  @override
  String get balancesPay => 'Pay';

  @override
  String get billSettledUp => 'Settled up';

  @override
  String get billPartialPayment => 'Partial payment';

  @override
  String get billPayment => 'Payment';

  @override
  String billStillOpen(String amount) {
    return '$amount still open';
  }

  @override
  String billSettlementLine(String from, String to, String title) {
    return '$from → $to · $title';
  }

  @override
  String get homeSettledUp => 'Settled up';

  @override
  String billSettlementPair(String from, String to) {
    return '$from → $to';
  }

  @override
  String paymentCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count payments',
      one: '1 payment',
    );
    return '$_temp0';
  }

  @override
  String membersManagedBy(String names) {
    return 'Managed by $names';
  }

  @override
  String get membersAddManaged => 'Add someone without the app';

  @override
  String get managedAddExplanation =>
      'For example a child or a grandparent. You enter their bills and payments for them. Once they have Teili, you can hand their place over to them.';

  @override
  String get managedNameLabel => 'Name';

  @override
  String get managedAdd => 'Add';

  @override
  String get managedRename => 'Change name';

  @override
  String managedAddGuardian(String name) {
    return 'Let someone manage $name too';
  }

  @override
  String managedPickGuardian(String name) {
    return 'Who should manage $name too?';
  }

  @override
  String managedNoOneToAdd(String name) {
    return 'Everyone in the group already manages $name.';
  }

  @override
  String managedStepDown(String name) {
    return 'Stop managing $name';
  }

  @override
  String managedLastGuardian(String name) {
    return 'Only you manage $name. Let someone else manage $name too before you stop.';
  }

  @override
  String managedHandOver(String name) {
    return 'Hand over to $name';
  }

  @override
  String managedHandoverExplanation(String name) {
    return 'Once $name has Teili, they tap Join a group and scan this code, or tap the link you share with them. That way they join with their own phone and take over their bills and balance. The code works only once and stops working when you show a new one, so show it to $name only.';
  }

  @override
  String claimTitle(String name) {
    return 'Take over the place of $name?';
  }

  @override
  String claimExplanation(String group, String name) {
    return 'You join $group with this phone and take over the bills and balance of $name.';
  }

  @override
  String claimKeepName(String name) {
    return 'Keep the name $name';
  }

  @override
  String get claimConfirm => 'Take over';

  @override
  String get claimAlreadyMember =>
      'You are or were in this group already, so you can\'t take over another place in it.';

  @override
  String get claimTaken => 'This place was already taken over.';

  @override
  String get claimCodeInvalid =>
      'This code no longer works. Ask for a new one.';

  @override
  String get claimPending =>
      'The takeover completes at your next sync with a member.';

  @override
  String claimDone(String name) {
    return 'You took over the place of $name.';
  }

  @override
  String activityAddedManaged(String who, String name) {
    return '$who added $name, who has no app';
  }

  @override
  String activityRenamedManaged(String who, String name) {
    return '$who renamed $name';
  }

  @override
  String activityGuardianAdded(String who, String guardian, String name) {
    return '$who let $guardian manage $name too';
  }

  @override
  String activityGuardianRemoved(String who, String name) {
    return '$who stopped managing $name';
  }

  @override
  String activityHandover(String who, String name) {
    return '$who showed $name a hand-over code';
  }

  @override
  String activityClaimed(String who) {
    return '$who now uses Teili on their own phone';
  }

  @override
  String activityCategoryAdded(String who, String name) {
    return '$who added the category $name';
  }

  @override
  String activityCategoryRenamed(String who, String from, String to) {
    return '$who renamed the category $from to $to';
  }

  @override
  String get changeNoCategory => 'no category';

  @override
  String changeCategory(String name) {
    return 'category $name';
  }

  @override
  String get expenseCategory => 'Category (optional)';

  @override
  String categoryAdd(String name) {
    return 'Add category “$name”';
  }

  @override
  String get categoryClear => 'Remove category';

  @override
  String get groupCategories => 'Categories';

  @override
  String get categoriesEmpty =>
      'No categories yet. Add one with + or when you add a bill.';

  @override
  String get categoryRename => 'Rename category';

  @override
  String get categoryMergeTitle => 'Merge categories?';

  @override
  String categoryMergeText(String name) {
    return 'There is already a category $name. The bills of both will then be in $name.';
  }

  @override
  String get categoryMerge => 'Merge';

  @override
  String get billsSearch => 'Search bills';

  @override
  String get billsSearchHint => 'Description, person, category or amount';

  @override
  String get billsAllCategories => 'All categories';

  @override
  String get billsNoMatch => 'No bill matches your search.';

  @override
  String get billsSearchClose => 'Close search';

  @override
  String managedRemoveGuardian(String name) {
    return 'Stop someone managing $name';
  }

  @override
  String managedPickRemove(String name) {
    return 'Who should no longer manage $name?';
  }

  @override
  String managedRemoveTitle(String guardian, String name) {
    return 'Stop $guardian managing $name?';
  }

  @override
  String managedRemoveText(String guardian, String name) {
    return '$guardian stays in the group and all bills stay as they are. $guardian just can\'t change $name or hand $name over any more.';
  }

  @override
  String get managedRemoveConfirm => 'Remove';

  @override
  String activityGuardianRemovedBy(String who, String guardian, String name) {
    return '$who no longer lets $guardian manage $name';
  }

  @override
  String newsGuardianAdded(String who, String name) {
    return '$who lets you manage $name too';
  }

  @override
  String newsGuardianRemoved(String who, String name) {
    return '$who no longer lets you manage $name';
  }

  @override
  String get receiptScan => 'Scan receipt';

  @override
  String get receiptTakePhoto => 'Take a photo';

  @override
  String get receiptFromGallery => 'Choose from gallery';

  @override
  String get receiptReading => 'Reading the receipt on this phone';

  @override
  String get receiptFilled =>
      'Filled in from the receipt. Please check before saving.';

  @override
  String get receiptNoTotal =>
      'No total found on this receipt. Try a sharper photo with the whole receipt in view.';

  @override
  String get receiptCheck => 'From the receipt, please check';

  @override
  String get receiptNoCamera =>
      'Teili can\'t use the camera. You can allow it in the Android settings.';

  @override
  String get homeAboutTeili => 'About Teili';

  @override
  String activityCategoryRemoved(String who, String name) {
    return '$who removed the category $name';
  }

  @override
  String get categoryNew => 'Add category';

  @override
  String get categoryName => 'Name';

  @override
  String categoryExists(String name) {
    return 'There is already a category $name.';
  }

  @override
  String categoryActions(String name) {
    return 'More for $name';
  }

  @override
  String get categoryRenameAction => 'Rename';

  @override
  String get categoryMergeInto => 'Merge into…';

  @override
  String categoryMergePick(String name) {
    return 'Merge $name into';
  }

  @override
  String categoryMergeMoves(int count, String name, String target) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bills move from $name to $target.',
      one: '1 bill moves from $name to $target.',
      zero: '$name has no bills. It is merged into $target.',
    );
    return '$_temp0';
  }

  @override
  String get categoryRemove => 'Remove';

  @override
  String categoryRemoveTitle(String name) {
    return 'Remove $name?';
  }

  @override
  String categoryRemoveText(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'The $count bills in it stay, just without a category.',
      one: 'The 1 bill in it stays, just without a category.',
      zero: 'No bill is in this category.',
    );
    return '$_temp0';
  }

  @override
  String get receiptFromPdf => 'Choose PDF';

  @override
  String get receiptPdfLocked =>
      'This PDF is protected with a password, so Teili can\'t read it.';

  @override
  String get receiptPdfBroken =>
      'Teili can\'t open this PDF. It may be damaged.';

  @override
  String get receiptNoPicker =>
      'No app to choose a PDF was found on this phone.';

  @override
  String activityGroupStyled(String who) {
    return '$who changed the look of the group';
  }

  @override
  String activityGroupPictureSet(String who) {
    return '$who changed the group picture';
  }

  @override
  String activityGroupPictureRemoved(String who) {
    return '$who removed the group picture';
  }

  @override
  String get groupColorBlue => 'Blue';

  @override
  String get groupColorTeal => 'Teal';

  @override
  String get groupColorGreen => 'Green';

  @override
  String get groupColorAmber => 'Yellow';

  @override
  String get groupColorOrange => 'Orange';

  @override
  String get groupColorRed => 'Coral';

  @override
  String get groupColorPink => 'Rose';

  @override
  String get groupColorPurple => 'Purple';

  @override
  String get groupColorMint => 'Mint';

  @override
  String get groupColorSky => 'Sky';

  @override
  String get groupColorSlate => 'Slate';

  @override
  String get groupColorPlum => 'Plum';

  @override
  String get groupColorSand => 'Sand';

  @override
  String get groupColorLime => 'Lime';

  @override
  String get groupLook => 'Look and picture';

  @override
  String get groupLookColor => 'Colour';

  @override
  String get groupLookIcon => 'Icon';

  @override
  String get groupLookColorAuto => 'Automatic colour';

  @override
  String get groupIconAutomatic => 'Automatic';

  @override
  String groupIconAutomaticNow(String icon) {
    return 'Fits the group name, now $icon';
  }

  @override
  String get groupIconChoose => 'Choose an icon';

  @override
  String get groupIconSearch => 'Search in English or German';

  @override
  String get groupIconSearchClear => 'Clear search';

  @override
  String groupIconNoneFound(String query) {
    return 'No icon found for \"$query\". Try another word in English or German.';
  }

  @override
  String groupIconResults(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count icons',
      one: '1 icon',
    );
    return '$_temp0';
  }

  @override
  String get iconSectionTravel => 'Travel and places';

  @override
  String get iconSectionHome => 'Home';

  @override
  String get iconSectionFood => 'Food and drink';

  @override
  String get iconSectionSports => 'Sports';

  @override
  String get iconSectionHobbies => 'Hobbies and games';

  @override
  String get iconSectionNature => 'Nature and animals';

  @override
  String get iconSectionVehicles => 'Vehicles';

  @override
  String get iconSectionEvents => 'Events and people';

  @override
  String get iconSectionWork => 'Work and school';

  @override
  String get iconSectionHealth => 'Health and shopping';

  @override
  String get iconSectionMusic => 'Music and media';

  @override
  String get iconSectionMore => 'More';

  @override
  String get groupPicture => 'Background picture';

  @override
  String get groupPictureShared =>
      'Everyone in the group sees this picture. It is made smaller and sent encrypted, like the bills.';

  @override
  String get groupPictureTooBig =>
      'This picture could not be made small enough. Please choose another one.';

  @override
  String get groupPictureRemove => 'Remove picture';

  @override
  String get groupStatTotal => 'Total';

  @override
  String get groupStatToday => 'Today';

  @override
  String get groupStatYouOwe => 'You owe';

  @override
  String get groupStatOwed => 'You get';

  @override
  String get groupTabStats => 'Statistics';

  @override
  String get statsEmpty =>
      'No bills yet, so there is nothing to count. Add a bill and its figures show up here.';

  @override
  String get statsBills => 'Bills';

  @override
  String get statsTopDay => 'Most expensive day';

  @override
  String statsUnusualDates(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count bills are dated more than 10 years from today, so they are left out of the chart, the average and the most expensive day.',
      one: '1 bill is dated more than 10 years from today, so it is left out of the chart, the average and the most expensive day.',
    );
    return '$_temp0';
  }

  @override
  String get statsAveragePerDay => 'Average per day';

  @override
  String get statsAveragePerDaySpoken => 'Average per day';

  @override
  String get statsAveragePerMonth => 'Average per month';

  @override
  String get statsAveragePerMonthSpoken => 'Average per month';

  @override
  String statsByDay(String currency) {
    return 'Spending by day in $currency';
  }

  @override
  String statsByMonth(String currency) {
    return 'Spending by month in $currency';
  }

  @override
  String get statsByCategory => 'By category';

  @override
  String get statsNoCategory => 'No category';

  @override
  String get statsByPerson => 'By person';

  @override
  String get statsPersonNote =>
      'The share is what each person\'s part of the bills came to. Paid is what they paid for the group.';

  @override
  String statsShare(String amount) {
    return 'Share $amount';
  }

  @override
  String statsPaid(String amount) {
    return 'Paid $amount';
  }

  @override
  String statsBillCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bills',
      one: '1 bill',
    );
    return '$_temp0';
  }

  @override
  String get homeSortGroups => 'Sort groups';

  @override
  String get homeSortLatest => 'Latest change';

  @override
  String get homeSortName => 'Name';

  @override
  String get homeSortFavorites => 'Favorites';

  @override
  String get groupFavorite => 'Favorite';

  @override
  String get groupFavoriteAdd => 'Add to favorites';

  @override
  String get groupFavoriteRemove => 'Remove from favorites';

  @override
  String get groupFavoriteAdded => 'Added to favorites';

  @override
  String get groupFavoriteRemoved => 'Removed from favorites';

  @override
  String get identityBackup => 'Back up to a file';

  @override
  String get identityBackupNever => 'Not backed up yet';

  @override
  String identityBackupLast(String date) {
    return 'Last backup on $date';
  }

  @override
  String get identityRestoreFile => 'Restore from a file';

  @override
  String get identityRestoreFileInfo =>
      'Continue as the member of a backup, also without the old phone';

  @override
  String get identityOtherPhone => 'Another phone uses your identity too';

  @override
  String get identityOtherPhoneInfo =>
      'Entries of yours from another phone clashed with this one. Use your identity on one phone only, or some entries can be missing on other phones. Tap to hide this.';

  @override
  String get backupIntro =>
      'The file holds your identity, your favorites and your groups with all their bills and pictures. With it you can continue on a new phone even if this one is lost or broken. Keep it somewhere safe, such as on a USB stick or in your cloud. It is only stored where you put it.';

  @override
  String get backupPasswordTitle => 'Password for the backup';

  @override
  String get backupPasswordInfo =>
      'Nobody can recover a forgotten password, not even Teili. Anyone with the file and the password can act as you in your groups.';

  @override
  String get backupPassword => 'Password';

  @override
  String get backupPasswordAgain => 'Same password again';

  @override
  String get backupSave => 'Save';

  @override
  String get backupSaved => 'Backup saved';

  @override
  String get backupSaveFailed =>
      'The backup could not be saved. Try another place.';

  @override
  String get backupWrongPassword => 'Wrong password. Try again.';

  @override
  String get backupDamaged =>
      'This backup is damaged and cannot be read. Nothing was changed.';

  @override
  String get backupNotBackup =>
      'This file is no Teili backup. Nothing was changed.';

  @override
  String get backupNewer =>
      'This backup is from a newer version of Teili. Update Teili and try again. Nothing was changed.';

  @override
  String get backupReadFailed =>
      'The file could not be read. Nothing was changed.';

  @override
  String get backupBlocked =>
      'This phone already has groups of another member. A backup of someone else can only be restored before the first group. Nothing was changed.';

  @override
  String get backupRestoreTitle => 'Restore this backup?';

  @override
  String backupReplaceText(String name, String groups, String date) {
    return 'You continue as $name with $groups from the backup of $date. Your avatar and name on this phone are replaced. Bills you added after that day come back only if another member or a relay still has them.';
  }

  @override
  String backupMergeText(String date) {
    return 'This backup of $date is of you. Groups and bills missing on this phone are added from it. Nothing is removed.';
  }

  @override
  String get backupRestore => 'Restore';

  @override
  String get backupRestored => 'Backup restored';

  @override
  String get backupRestoredCatchingUp =>
      'Backup restored. Your groups catch up with the others before you can change anything.';

  @override
  String get groupCatchingUp =>
      'This group came back from a backup. You can change it again once this phone has synced with another member\'s phone or found your newer entries on a relay. Otherwise bills you added after the backup could clash with new ones.';

  @override
  String get groupWriteAnyway => 'Change anyway';

  @override
  String get groupWriteAnywayTitle => 'Change the group anyway?';

  @override
  String get groupWriteAnywayText =>
      'No other member\'s phone has been reached since the restore. If you added bills or payments on your old phone after the backup and another member already has them, one of them or a new entry can stay missing on some phones. Only do this if nobody else uses the group any more or you added nothing after the backup.';

  @override
  String get joinCatchingUp =>
      'This group came back from a backup and has not reached another member yet. Try again when you are near the person who invited you.';

  @override
  String get backupMemory =>
      'This phone has too little free memory for the backup. Close other apps and try again.';

  @override
  String get backupVerifyFailed =>
      'The backup could not be read back from where it was saved, so it may be incomplete. Try another place.';

  @override
  String backupDropped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count entries in the backup had a wrong signature and were left out.',
      one: '1 entry in the backup had a wrong signature and was left out.',
    );
    return '$_temp0';
  }

  @override
  String get identityRestoreUnfinished =>
      'A restore from a file was cut short. Restore the same file again to finish it.';
}
