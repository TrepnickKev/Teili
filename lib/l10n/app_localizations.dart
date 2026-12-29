import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('de'),
    Locale('en'),
  ];

  /// No description provided for @commonCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get commonCancel;

  /// No description provided for @commonSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get commonSave;

  /// No description provided for @commonContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get commonContinue;

  /// No description provided for @commonCreate.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get commonCreate;

  /// No description provided for @commonDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get commonDelete;

  /// No description provided for @commonPaste.
  ///
  /// In en, this message translates to:
  /// **'Paste'**
  String get commonPaste;

  /// No description provided for @commonScanQr.
  ///
  /// In en, this message translates to:
  /// **'Scan QR'**
  String get commonScanQr;

  /// No description provided for @commonCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get commonCopied;

  /// No description provided for @commonNo.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get commonNo;

  /// No description provided for @commonShow.
  ///
  /// In en, this message translates to:
  /// **'Show'**
  String get commonShow;

  /// No description provided for @commonHide.
  ///
  /// In en, this message translates to:
  /// **'Hide'**
  String get commonHide;

  /// No description provided for @commonSomeone.
  ///
  /// In en, this message translates to:
  /// **'Someone'**
  String get commonSomeone;

  /// intl DateFormat pattern for a day this year, e.g. Mon, 7 Dec
  ///
  /// In en, this message translates to:
  /// **'EEE, d MMM'**
  String get datePatternWeekdayDayMonth;

  /// intl DateFormat pattern, e.g. Thu, 10 Dec 2026
  ///
  /// In en, this message translates to:
  /// **'EEE, d MMM y'**
  String get datePatternWeekdayDayMonthYear;

  /// intl DateFormat pattern, e.g. 28 Nov
  ///
  /// In en, this message translates to:
  /// **'d MMM'**
  String get datePatternDayMonth;

  /// intl DateFormat pattern, e.g. 10 Dec 2026
  ///
  /// In en, this message translates to:
  /// **'d MMM y'**
  String get datePatternDayMonthYear;

  /// intl DateFormat pattern for the first day of a range within one month, e.g. the 7 in 7 – 10 Dec 2026
  ///
  /// In en, this message translates to:
  /// **'d'**
  String get datePatternDay;

  /// No description provided for @dateToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get dateToday;

  /// No description provided for @dateYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get dateYesterday;

  /// No description provided for @dateRange.
  ///
  /// In en, this message translates to:
  /// **'{first} – {last}'**
  String dateRange(String first, String last);

  /// No description provided for @dateWithTime.
  ///
  /// In en, this message translates to:
  /// **'{day}, {time}'**
  String dateWithTime(String day, String time);

  /// No description provided for @welcomeAnotherAvatar.
  ///
  /// In en, this message translates to:
  /// **'Another avatar'**
  String get welcomeAnotherAvatar;

  /// No description provided for @welcomeIntro.
  ///
  /// In en, this message translates to:
  /// **'This is you. Your avatar comes from a key created on this phone. There is no account and no server. Roll until you like it. Once you create or join a group, it stays fixed, also when you move to a new phone later.'**
  String get welcomeIntro;

  /// No description provided for @welcomeNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Your name, as friends see it'**
  String get welcomeNameLabel;

  /// No description provided for @restoreFromOldPhone.
  ///
  /// In en, this message translates to:
  /// **'Restore from old phone'**
  String get restoreFromOldPhone;

  /// No description provided for @homeJoinGroup.
  ///
  /// In en, this message translates to:
  /// **'Join a group'**
  String get homeJoinGroup;

  /// No description provided for @homeSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get homeSettings;

  /// No description provided for @homeEmpty.
  ///
  /// In en, this message translates to:
  /// **'No groups yet.\nCreate one, or join with an invite from a friend.\n\nGroups are stored only on their members\' phones.'**
  String get homeEmpty;

  /// No description provided for @groupJoining.
  ///
  /// In en, this message translates to:
  /// **'Joining…'**
  String get groupJoining;

  /// No description provided for @homeWaitingForSync.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the first sync with a member'**
  String get homeWaitingForSync;

  /// No description provided for @memberCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 member} other{{count} members}}'**
  String memberCount(int count);

  /// No description provided for @billCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 bill} other{{count} bills}}'**
  String billCount(int count);

  /// No description provided for @homeNewGroup.
  ///
  /// In en, this message translates to:
  /// **'New group'**
  String get homeNewGroup;

  /// No description provided for @homeGroupNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name (e.g. Lisbon trip, Flat)'**
  String get homeGroupNameLabel;

  /// No description provided for @homeCurrencyLabel.
  ///
  /// In en, this message translates to:
  /// **'Currency'**
  String get homeCurrencyLabel;

  /// No description provided for @homeScanInviteQr.
  ///
  /// In en, this message translates to:
  /// **'Scan invite QR code'**
  String get homeScanInviteQr;

  /// No description provided for @homePasteInviteLink.
  ///
  /// In en, this message translates to:
  /// **'Paste invite link'**
  String get homePasteInviteLink;

  /// No description provided for @homeScanInvite.
  ///
  /// In en, this message translates to:
  /// **'Scan invite'**
  String get homeScanInvite;

  /// No description provided for @homeNotAnInvite.
  ///
  /// In en, this message translates to:
  /// **'That is not a Teili invite'**
  String get homeNotAnInvite;

  /// No description provided for @homeJoinedWaiting.
  ///
  /// In en, this message translates to:
  /// **'Joined. The bills arrive at the next sync with a member.'**
  String get homeJoinedWaiting;

  /// No description provided for @homeJoinedSynced.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Joined and synced 1 entry.} other{Joined and synced {count} entries.}}'**
  String homeJoinedSynced(int count);

  /// No description provided for @homeYourName.
  ///
  /// In en, this message translates to:
  /// **'Your name'**
  String get homeYourName;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @settingsNotificationsDenied.
  ///
  /// In en, this message translates to:
  /// **'Teili may not show notifications. You can allow them in the Android settings.'**
  String get settingsNotificationsDenied;

  /// No description provided for @settingsNotifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get settingsNotifications;

  /// No description provided for @settingsNotificationsInfo.
  ///
  /// In en, this message translates to:
  /// **'Tells you about new bills and members while Teili is closed. Teili checks the Nostr relays about every 15 minutes. Android may wait longer to save battery. Groups set to Wi-Fi only are not checked.'**
  String get settingsNotificationsInfo;

  /// No description provided for @settingsNotificationsAndroidOnly.
  ///
  /// In en, this message translates to:
  /// **'Only available on Android for now.'**
  String get settingsNotificationsAndroidOnly;

  /// No description provided for @settingsLightningAddress.
  ///
  /// In en, this message translates to:
  /// **'Lightning address'**
  String get settingsLightningAddress;

  /// No description provided for @settingsLightningAddressEmpty.
  ///
  /// In en, this message translates to:
  /// **'Optional. Lets others pay you back with Lightning'**
  String get settingsLightningAddressEmpty;

  /// No description provided for @settingsAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsAbout;

  /// No description provided for @settingsLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsLanguage;

  /// No description provided for @settingsTheme.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get settingsTheme;

  /// No description provided for @settingsThemeSystem.
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get settingsThemeSystem;

  /// No description provided for @settingsThemeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get settingsThemeLight;

  /// No description provided for @settingsThemeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get settingsThemeDark;

  /// No description provided for @settingsLanguageSystem.
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get settingsLanguageSystem;

  /// No description provided for @aboutAddressCopied.
  ///
  /// In en, this message translates to:
  /// **'Address copied'**
  String get aboutAddressCopied;

  /// No description provided for @aboutNoWallet.
  ///
  /// In en, this message translates to:
  /// **'No Lightning wallet found. Address copied.'**
  String get aboutNoWallet;

  /// No description provided for @aboutVersion.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String aboutVersion(String version);

  /// No description provided for @aboutLicense.
  ///
  /// In en, this message translates to:
  /// **'Licensed under the GNU GPL v3'**
  String get aboutLicense;

  /// No description provided for @aboutDescription.
  ///
  /// In en, this message translates to:
  /// **'Teili splits bills within a group. Each group lives only on its members\' phones and syncs directly between them, or through Nostr relays that only see encrypted data. There is no account and no Teili server. Once every member deletes a group, it is gone.'**
  String get aboutDescription;

  /// No description provided for @aboutLicenses.
  ///
  /// In en, this message translates to:
  /// **'Open-source licenses'**
  String get aboutLicenses;

  /// No description provided for @aboutSupport.
  ///
  /// In en, this message translates to:
  /// **'Support development'**
  String get aboutSupport;

  /// No description provided for @aboutSupportText.
  ///
  /// In en, this message translates to:
  /// **'Teili is built and maintained in spare time. If it makes splitting bills with friends easier, consider tossing a few sats via Lightning or Bitcoin. Every bit keeps the project alive. Thank you! Reporting bugs or feature requests on GitHub is just as welcome.'**
  String get aboutSupportText;

  /// No description provided for @aboutDonate.
  ///
  /// In en, this message translates to:
  /// **'Donate via Lightning or Bitcoin'**
  String get aboutDonate;

  /// No description provided for @aboutNoBrowser.
  ///
  /// In en, this message translates to:
  /// **'No browser found. Link copied.'**
  String get aboutNoBrowser;

  /// No description provided for @aboutContributeOnGithub.
  ///
  /// In en, this message translates to:
  /// **'Contribute on GitHub'**
  String get aboutContributeOnGithub;

  /// No description provided for @aboutCopyAddress.
  ///
  /// In en, this message translates to:
  /// **'Copy address'**
  String get aboutCopyAddress;

  /// No description provided for @groupSyncNow.
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get groupSyncNow;

  /// No description provided for @groupSyncWithCode.
  ///
  /// In en, this message translates to:
  /// **'Sync with a code'**
  String get groupSyncWithCode;

  /// No description provided for @groupSyncNobody.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t reach anyone in the group. Check the connection and try again.'**
  String get groupSyncNobody;

  /// No description provided for @groupInvite.
  ///
  /// In en, this message translates to:
  /// **'Invite someone'**
  String get groupInvite;

  /// No description provided for @groupSyncMode.
  ///
  /// In en, this message translates to:
  /// **'Sync mode'**
  String get groupSyncMode;

  /// No description provided for @groupDeleteFromPhone.
  ///
  /// In en, this message translates to:
  /// **'Delete from this phone'**
  String get groupDeleteFromPhone;

  /// No description provided for @groupTabBills.
  ///
  /// In en, this message translates to:
  /// **'Bills'**
  String get groupTabBills;

  /// No description provided for @groupTabBalances.
  ///
  /// In en, this message translates to:
  /// **'Balances'**
  String get groupTabBalances;

  /// No description provided for @groupTabMembers.
  ///
  /// In en, this message translates to:
  /// **'Members'**
  String get groupTabMembers;

  /// No description provided for @groupNotJoinedYet.
  ///
  /// In en, this message translates to:
  /// **'You can see the group after your first sync with a member.\nTap the sync button, then scan or paste their sync code.'**
  String get groupNotJoinedYet;

  /// No description provided for @groupAddBill.
  ///
  /// In en, this message translates to:
  /// **'Add bill'**
  String get groupAddBill;

  /// No description provided for @groupInviteTitle.
  ///
  /// In en, this message translates to:
  /// **'Invite to {group}'**
  String groupInviteTitle(String group);

  /// No description provided for @groupInviteExplanation.
  ///
  /// In en, this message translates to:
  /// **'Let the new member scan this in Teili, or share the link with them. Tapping it opens Teili. Anyone with this code can join, so only share it with people you invite.\n\nOn the same Wi-Fi, their phone fetches all bills right away.'**
  String get groupInviteExplanation;

  /// No description provided for @groupShowSyncCode.
  ///
  /// In en, this message translates to:
  /// **'Show my sync code'**
  String get groupShowSyncCode;

  /// No description provided for @groupScanSyncCode.
  ///
  /// In en, this message translates to:
  /// **'Scan a member\'s sync code'**
  String get groupScanSyncCode;

  /// No description provided for @groupPasteSyncLink.
  ///
  /// In en, this message translates to:
  /// **'Paste a member\'s sync link'**
  String get groupPasteSyncLink;

  /// No description provided for @groupSyncedNew.
  ///
  /// In en, this message translates to:
  /// **'Synced. {count} new'**
  String groupSyncedNew(int count);

  /// No description provided for @groupSyncedNothing.
  ///
  /// In en, this message translates to:
  /// **'Synced. Nothing new'**
  String get groupSyncedNothing;

  /// No description provided for @groupSyncNobodyWifiOnly.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t reach anyone in the group. Check the connection, or use Sync with a code in the menu.'**
  String get groupSyncNobodyWifiOnly;

  /// No description provided for @groupConnectWifi.
  ///
  /// In en, this message translates to:
  /// **'Connect to Wi-Fi to sync nearby'**
  String get groupConnectWifi;

  /// No description provided for @groupSyncCodeTitle.
  ///
  /// In en, this message translates to:
  /// **'Sync code'**
  String get groupSyncCodeTitle;

  /// No description provided for @groupSyncCodeExplanation.
  ///
  /// In en, this message translates to:
  /// **'Another member on the same Wi-Fi scans this to exchange all new bills both ways.'**
  String get groupSyncCodeExplanation;

  /// No description provided for @groupPasteSyncLinkTitle.
  ///
  /// In en, this message translates to:
  /// **'Paste sync link'**
  String get groupPasteSyncLinkTitle;

  /// No description provided for @groupScanSyncCodeTitle.
  ///
  /// In en, this message translates to:
  /// **'Scan sync code'**
  String get groupScanSyncCodeTitle;

  /// No description provided for @groupCodeNotForGroup.
  ///
  /// In en, this message translates to:
  /// **'That code is not for this group'**
  String get groupCodeNotForGroup;

  /// No description provided for @groupSyncFailed.
  ///
  /// In en, this message translates to:
  /// **'Sync failed: {error}'**
  String groupSyncFailed(String error);

  /// No description provided for @syncModeNostr.
  ///
  /// In en, this message translates to:
  /// **'Nostr Relay'**
  String get syncModeNostr;

  /// No description provided for @syncModeWlan.
  ///
  /// In en, this message translates to:
  /// **'Wi-Fi only'**
  String get syncModeWlan;

  /// No description provided for @syncModeNostrInfo.
  ///
  /// In en, this message translates to:
  /// **'Members stay up to date wherever they are. Public Nostr relays pass the changes on. They only store encrypted entries that expire after 90 days and cannot read them.'**
  String get syncModeNostrInfo;

  /// No description provided for @syncModeWlanInfo.
  ///
  /// In en, this message translates to:
  /// **'Nothing leaves your Wi-Fi, but phones only sync when two members have Teili open on the same network at the same time. Bills added on the go show up later. New members see nothing until they meet someone from the group. While the app is closed there are no notifications.'**
  String get syncModeWlanInfo;

  /// No description provided for @syncModeForEveryone.
  ///
  /// In en, this message translates to:
  /// **'This changes the setting for every member of the group.'**
  String get syncModeForEveryone;

  /// No description provided for @groupDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete from this phone?'**
  String get groupDeleteTitle;

  /// No description provided for @groupDeleteText.
  ///
  /// In en, this message translates to:
  /// **'The group and all its bills are removed from this phone. Other members keep their copies. Once everyone deletes it, it is gone.'**
  String get groupDeleteText;

  /// No description provided for @billsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No bills yet. Tap + to add one.'**
  String get billsEmpty;

  /// No description provided for @billSettlement.
  ///
  /// In en, this message translates to:
  /// **'{from} paid {to}'**
  String billSettlement(String from, String to);

  /// No description provided for @billPaidBy.
  ///
  /// In en, this message translates to:
  /// **'Paid by {name}'**
  String billPaidBy(String name);

  /// No description provided for @billSplitWays.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, other{split {count} ways}}'**
  String billSplitWays(int count);

  /// A bill shared by one person only, e.g. for Liam
  ///
  /// In en, this message translates to:
  /// **'for {name}'**
  String billForOne(String name);

  /// No description provided for @billSplitByPercentage.
  ///
  /// In en, this message translates to:
  /// **'split by percentage'**
  String get billSplitByPercentage;

  /// No description provided for @billLine.
  ///
  /// In en, this message translates to:
  /// **'{paidBy} · {split}'**
  String billLine(String paidBy, String split);

  /// No description provided for @billSettledWithLightning.
  ///
  /// In en, this message translates to:
  /// **'Settled up with Lightning'**
  String get billSettledWithLightning;

  /// No description provided for @billDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{title}\"?'**
  String billDeleteTitle(String title);

  /// No description provided for @balancesAllSettled.
  ///
  /// In en, this message translates to:
  /// **'All settled up'**
  String get balancesAllSettled;

  /// No description provided for @balancesToSettle.
  ///
  /// In en, this message translates to:
  /// **'To settle up'**
  String get balancesToSettle;

  /// No description provided for @balancesPays.
  ///
  /// In en, this message translates to:
  /// **'{from} pays {to}'**
  String balancesPays(String from, String to);

  /// No description provided for @balancesPayWithLightning.
  ///
  /// In en, this message translates to:
  /// **'Pay with Lightning'**
  String get balancesPayWithLightning;

  /// No description provided for @membersYou.
  ///
  /// In en, this message translates to:
  /// **'{name} (you)'**
  String membersYou(String name);

  /// No description provided for @membersLeft.
  ///
  /// In en, this message translates to:
  /// **'Left'**
  String get membersLeft;

  /// No description provided for @membersAddToEarlierBills.
  ///
  /// In en, this message translates to:
  /// **'Add to earlier bills'**
  String get membersAddToEarlierBills;

  /// No description provided for @expenseEnterDescriptionAmount.
  ///
  /// In en, this message translates to:
  /// **'Enter a description and an amount'**
  String get expenseEnterDescriptionAmount;

  /// No description provided for @expenseEnterPercentages.
  ///
  /// In en, this message translates to:
  /// **'Enter a percentage above 0 for everyone in the bill'**
  String get expenseEnterPercentages;

  /// No description provided for @expensePercentagesWrong.
  ///
  /// In en, this message translates to:
  /// **'The percentages add up to {total} %. They need to add up to 100 %.'**
  String expensePercentagesWrong(String total);

  /// No description provided for @expenseHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get expenseHistory;

  /// No description provided for @expenseAddTitle.
  ///
  /// In en, this message translates to:
  /// **'Add bill'**
  String get expenseAddTitle;

  /// No description provided for @expenseEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit bill'**
  String get expenseEditTitle;

  /// No description provided for @expenseDescription.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get expenseDescription;

  /// No description provided for @expenseAmount.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get expenseAmount;

  /// No description provided for @expenseDate.
  ///
  /// In en, this message translates to:
  /// **'Date of the bill'**
  String get expenseDate;

  /// No description provided for @expensePaidBy.
  ///
  /// In en, this message translates to:
  /// **'Paid by'**
  String get expensePaidBy;

  /// No description provided for @expenseSplitEqually.
  ///
  /// In en, this message translates to:
  /// **'Split equally'**
  String get expenseSplitEqually;

  /// No description provided for @expenseByPercentage.
  ///
  /// In en, this message translates to:
  /// **'By percentage'**
  String get expenseByPercentage;

  /// No description provided for @expensePercentTotal.
  ///
  /// In en, this message translates to:
  /// **'Total {total} % of 100 %'**
  String expensePercentTotal(String total);

  /// No description provided for @expenseSplitHow.
  ///
  /// In en, this message translates to:
  /// **'Split'**
  String get expenseSplitHow;

  /// No description provided for @expenseSplitUnequally.
  ///
  /// In en, this message translates to:
  /// **'Split unequally'**
  String get expenseSplitUnequally;

  /// No description provided for @expenseByShares.
  ///
  /// In en, this message translates to:
  /// **'By shares'**
  String get expenseByShares;

  /// No description provided for @expenseEnterAmountFirst.
  ///
  /// In en, this message translates to:
  /// **'Enter the amount first'**
  String get expenseEnterAmountFirst;

  /// No description provided for @expenseEnterAmounts.
  ///
  /// In en, this message translates to:
  /// **'Enter an amount above 0 for everyone in the bill'**
  String get expenseEnterAmounts;

  /// No description provided for @expenseExactDone.
  ///
  /// In en, this message translates to:
  /// **'Adds up to the amount'**
  String get expenseExactDone;

  /// No description provided for @expenseExactLeft.
  ///
  /// In en, this message translates to:
  /// **'{amount} still to split'**
  String expenseExactLeft(String amount);

  /// No description provided for @expenseExactOver.
  ///
  /// In en, this message translates to:
  /// **'{amount} too much'**
  String expenseExactOver(String amount);

  /// No description provided for @expenseEnterShares.
  ///
  /// In en, this message translates to:
  /// **'Enter a share above 0 for everyone in the bill'**
  String get expenseEnterShares;

  /// No description provided for @expenseSharesTotal.
  ///
  /// In en, this message translates to:
  /// **'Total {total}'**
  String expenseSharesTotal(String total);

  /// No description provided for @billSplitUnequally.
  ///
  /// In en, this message translates to:
  /// **'split unequally'**
  String get billSplitUnequally;

  /// No description provided for @billSplitByShares.
  ///
  /// In en, this message translates to:
  /// **'split by shares'**
  String get billSplitByShares;

  /// No description provided for @changeSplitUnequally.
  ///
  /// In en, this message translates to:
  /// **'split unequally'**
  String get changeSplitUnequally;

  /// No description provided for @changeSplitByShares.
  ///
  /// In en, this message translates to:
  /// **'split by shares'**
  String get changeSplitByShares;

  /// No description provided for @changeNewAmounts.
  ///
  /// In en, this message translates to:
  /// **'new amounts'**
  String get changeNewAmounts;

  /// No description provided for @changeNewShares.
  ///
  /// In en, this message translates to:
  /// **'new shares'**
  String get changeNewShares;

  /// No description provided for @identityTitle.
  ///
  /// In en, this message translates to:
  /// **'Your identity'**
  String get identityTitle;

  /// No description provided for @identityIntro.
  ///
  /// In en, this message translates to:
  /// **'Your avatar and member id come from a key that exists only on this phone. To keep them on a new phone, move them with a code, optionally protected by a passphrase. Your groups come along too.'**
  String get identityIntro;

  /// No description provided for @identityMove.
  ///
  /// In en, this message translates to:
  /// **'Move to a new phone'**
  String get identityMove;

  /// No description provided for @identityMoveInfo.
  ///
  /// In en, this message translates to:
  /// **'Shows a code to scan on the new phone'**
  String get identityMoveInfo;

  /// No description provided for @identityRestoreInfo.
  ///
  /// In en, this message translates to:
  /// **'Continue as the member you were on your old phone'**
  String get identityRestoreInfo;

  /// No description provided for @identityRestoreNotPossible.
  ///
  /// In en, this message translates to:
  /// **'Only possible before this phone has any group'**
  String get identityRestoreNotPossible;

  /// No description provided for @identityAnotherAvatarInfo.
  ///
  /// In en, this message translates to:
  /// **'Rolls a new key. Possible until you create or join a group.'**
  String get identityAnotherAvatarInfo;

  /// No description provided for @identityRerollNotPossible.
  ///
  /// In en, this message translates to:
  /// **'Not possible any more, because you are in a group'**
  String get identityRerollNotPossible;

  /// No description provided for @identityPreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing…'**
  String get identityPreparing;

  /// No description provided for @identityEncrypting.
  ///
  /// In en, this message translates to:
  /// **'Encrypting…'**
  String get identityEncrypting;

  /// No description provided for @identityDecrypting.
  ///
  /// In en, this message translates to:
  /// **'Decrypting…'**
  String get identityDecrypting;

  /// No description provided for @identityWarningSealed.
  ///
  /// In en, this message translates to:
  /// **'Anyone with this code and your passphrase can act as you in all your groups. After moving, stop using Teili on this phone and delete the app. The same identity on two phones at once causes conflicts.'**
  String get identityWarningSealed;

  /// No description provided for @identityWarningOpen.
  ///
  /// In en, this message translates to:
  /// **'This code has no passphrase, so anyone who sees it can act as you in all your groups. Only show it to your new phone. Do not send it through a chat and do not take a screenshot of it. After moving, stop using Teili on this phone and delete the app. The same identity on two phones at once causes conflicts.'**
  String get identityWarningOpen;

  /// No description provided for @identityCopyCode.
  ///
  /// In en, this message translates to:
  /// **'Copy code'**
  String get identityCopyCode;

  /// No description provided for @identityMoveGroups.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{your group} other{your {count} groups}}'**
  String identityMoveGroups(int count);

  /// No description provided for @identityMoveExplanationOpen.
  ///
  /// In en, this message translates to:
  /// **'On the new phone, install Teili, tap \"Restore from old phone\" and scan this code or paste it. Your avatar, your name and {groups} come along. The bills arrive from the other members and the relays.'**
  String identityMoveExplanationOpen(String groups);

  /// No description provided for @identityMoveExplanationSealed.
  ///
  /// In en, this message translates to:
  /// **'On the new phone, install Teili, tap \"Restore from old phone\" and scan this code or paste it, then enter your passphrase. Your avatar, your name and {groups} come along. The bills arrive from the other members and the relays.'**
  String identityMoveExplanationSealed(String groups);

  /// No description provided for @identityScanFromOldPhone.
  ///
  /// In en, this message translates to:
  /// **'Scan code from old phone'**
  String get identityScanFromOldPhone;

  /// No description provided for @identityPasteCode.
  ///
  /// In en, this message translates to:
  /// **'Paste code'**
  String get identityPasteCode;

  /// No description provided for @identityPasteFromOldPhone.
  ///
  /// In en, this message translates to:
  /// **'Paste code from old phone'**
  String get identityPasteFromOldPhone;

  /// No description provided for @identityScanCode.
  ///
  /// In en, this message translates to:
  /// **'Scan code'**
  String get identityScanCode;

  /// No description provided for @identityNotMoveCode.
  ///
  /// In en, this message translates to:
  /// **'That is not a Teili move code'**
  String get identityNotMoveCode;

  /// No description provided for @identityCodeDamaged.
  ///
  /// In en, this message translates to:
  /// **'The code is incomplete or damaged'**
  String get identityCodeDamaged;

  /// No description provided for @identityWrongPassphrase.
  ///
  /// In en, this message translates to:
  /// **'Wrong passphrase, or the code is incomplete'**
  String get identityWrongPassphrase;

  /// No description provided for @identityWelcomeBack.
  ///
  /// In en, this message translates to:
  /// **'Welcome back'**
  String get identityWelcomeBack;

  /// No description provided for @identityWelcomeBackGroups.
  ///
  /// In en, this message translates to:
  /// **'Welcome back. Your groups fill in at the next sync.'**
  String get identityWelcomeBackGroups;

  /// No description provided for @passphraseMinLength.
  ///
  /// In en, this message translates to:
  /// **'At least {count} characters'**
  String passphraseMinLength(int count);

  /// No description provided for @passphraseMismatch.
  ///
  /// In en, this message translates to:
  /// **'The two entries differ'**
  String get passphraseMismatch;

  /// No description provided for @passphraseOptionalTitle.
  ///
  /// In en, this message translates to:
  /// **'Passphrase (optional)'**
  String get passphraseOptionalTitle;

  /// No description provided for @passphrase.
  ///
  /// In en, this message translates to:
  /// **'Passphrase'**
  String get passphrase;

  /// No description provided for @passphraseInfo.
  ///
  /// In en, this message translates to:
  /// **'If you set one, you need it on the new phone. Without one, anyone who sees the code can act as you.'**
  String get passphraseInfo;

  /// No description provided for @passphraseAgain.
  ///
  /// In en, this message translates to:
  /// **'Same passphrase again'**
  String get passphraseAgain;

  /// No description provided for @passphraseNone.
  ///
  /// In en, this message translates to:
  /// **'Without passphrase'**
  String get passphraseNone;

  /// No description provided for @earlierNewMember.
  ///
  /// In en, this message translates to:
  /// **'The new member'**
  String get earlierNewMember;

  /// No description provided for @earlierJoinedTitle.
  ///
  /// In en, this message translates to:
  /// **'{name} joined. Share earlier bills?'**
  String earlierJoinedTitle(String name);

  /// No description provided for @earlierAddTitle.
  ///
  /// In en, this message translates to:
  /// **'Add {name} to earlier bills?'**
  String earlierAddTitle(String name);

  /// No description provided for @earlierText.
  ///
  /// In en, this message translates to:
  /// **'These bills were added before {name} joined. Ticked bills are split again to include them.'**
  String earlierText(String name);

  /// No description provided for @earlierBillLine.
  ///
  /// In en, this message translates to:
  /// **'{amount} · {split}'**
  String earlierBillLine(String amount, String split);

  /// No description provided for @earlierKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep as is'**
  String get earlierKeep;

  /// No description provided for @earlierInclude.
  ///
  /// In en, this message translates to:
  /// **'Include in {count}'**
  String earlierInclude(int count);

  /// No description provided for @pasteNotValidLink.
  ///
  /// In en, this message translates to:
  /// **'Not a valid link'**
  String get pasteNotValidLink;

  /// No description provided for @scanCameraUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Camera unavailable: {error}'**
  String scanCameraUnavailable(String error);

  /// No description provided for @qrCopyAsLink.
  ///
  /// In en, this message translates to:
  /// **'Copy as link'**
  String get qrCopyAsLink;

  /// No description provided for @qrShareLink.
  ///
  /// In en, this message translates to:
  /// **'Share link'**
  String get qrShareLink;

  /// No description provided for @joinProgressTitle.
  ///
  /// In en, this message translates to:
  /// **'Joining {name}'**
  String joinProgressTitle(String name);

  /// No description provided for @joinStepStart.
  ///
  /// In en, this message translates to:
  /// **'Getting ready to join.'**
  String get joinStepStart;

  /// No description provided for @joinStepNearby.
  ///
  /// In en, this message translates to:
  /// **'Looking for the inviting phone nearby.'**
  String get joinStepNearby;

  /// No description provided for @joinStepRelays.
  ///
  /// In en, this message translates to:
  /// **'Fetching the bills from the relays.'**
  String get joinStepRelays;

  /// No description provided for @joinSlow.
  ///
  /// In en, this message translates to:
  /// **'This is taking a while. The group is already added and fills in as soon as another member is online.'**
  String get joinSlow;

  /// No description provided for @joinInBackground.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get joinInBackground;

  /// No description provided for @joinAskTitle.
  ///
  /// In en, this message translates to:
  /// **'Join {name}?'**
  String joinAskTitle(String name);

  /// No description provided for @joinAskText.
  ///
  /// In en, this message translates to:
  /// **'The members of this group see your name and, if you set one, your Lightning address. Only join groups of people you know.'**
  String get joinAskText;

  /// No description provided for @joinAskConfirm.
  ///
  /// In en, this message translates to:
  /// **'Join'**
  String get joinAskConfirm;

  /// No description provided for @joinBusy.
  ///
  /// In en, this message translates to:
  /// **'Teili is still joining a group. Tap the link again once it is done.'**
  String get joinBusy;

  /// No description provided for @joinSlowHandover.
  ///
  /// In en, this message translates to:
  /// **'This is taking a while. Keep Teili open until it is done. If you close it, use the code again later.'**
  String get joinSlowHandover;

  /// No description provided for @qrTooLong.
  ///
  /// In en, this message translates to:
  /// **'Too long for a QR code. Use \"{label}\" below instead.'**
  String qrTooLong(String label);

  /// No description provided for @lightningRemoved.
  ///
  /// In en, this message translates to:
  /// **'Lightning address removed'**
  String get lightningRemoved;

  /// No description provided for @lightningGroupsNowShow.
  ///
  /// In en, this message translates to:
  /// **'Your groups now show {address}'**
  String lightningGroupsNowShow(String address);

  /// No description provided for @lightningNotFound.
  ///
  /// In en, this message translates to:
  /// **'No Lightning address or LNURL found in it'**
  String get lightningNotFound;

  /// No description provided for @lightningNotPayRequest.
  ///
  /// In en, this message translates to:
  /// **'This LNURL is not for receiving payments (it may be for withdrawing or logging in). Use the receive LNURL or Lightning address of your wallet.'**
  String get lightningNotPayRequest;

  /// No description provided for @lightningUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Could not check this LNURL. Check the connection and try again.'**
  String get lightningUnreachable;

  /// No description provided for @lightningScanTitle.
  ///
  /// In en, this message translates to:
  /// **'Scan Lightning address or LNURL'**
  String get lightningScanTitle;

  /// No description provided for @lightningDialogText.
  ///
  /// In en, this message translates to:
  /// **'Optional. Members who owe you money can then pay you back with any Lightning wallet. Enter a Lightning address (name@domain) or an LNURL-pay. Leave empty to remove it.'**
  String get lightningDialogText;

  /// No description provided for @lightningFormatHint.
  ///
  /// In en, this message translates to:
  /// **'Looks like name@domain or LNURL1…'**
  String get lightningFormatHint;

  /// No description provided for @lightningAskingInvoice.
  ///
  /// In en, this message translates to:
  /// **'Asking for an invoice…'**
  String get lightningAskingInvoice;

  /// No description provided for @lightningPayTitle.
  ///
  /// In en, this message translates to:
  /// **'Pay {name} {amount}'**
  String lightningPayTitle(String name, String amount);

  /// No description provided for @lightningPayEstimate.
  ///
  /// In en, this message translates to:
  /// **'About {sats} sats at the current rate. That is an estimate. The exchange rate moves, so it can differ slightly from {amount}.\n\nYour wallet opens with the invoice for {address}.'**
  String lightningPayEstimate(String sats, String amount, String address);

  /// No description provided for @lightningPayNoInvoice.
  ///
  /// In en, this message translates to:
  /// **'Teili could not get an invoice with the amount. Your wallet opens with {address}. Enter the amount there, {amount} in sats.'**
  String lightningPayNoInvoice(String address, String amount);

  /// No description provided for @lightningOpenWallet.
  ///
  /// In en, this message translates to:
  /// **'Open wallet'**
  String get lightningOpenWallet;

  /// No description provided for @lightningInvoiceCopied.
  ///
  /// In en, this message translates to:
  /// **'No Lightning wallet was found, so the invoice was copied. Paste it into a wallet to pay.'**
  String get lightningInvoiceCopied;

  /// No description provided for @lightningAddressCopied.
  ///
  /// In en, this message translates to:
  /// **'No Lightning wallet was found, so the address or LNURL was copied. Pay {amount} to it from a wallet.'**
  String lightningAddressCopied(String amount);

  /// No description provided for @lightningDidPay.
  ///
  /// In en, this message translates to:
  /// **'Did the payment go through?'**
  String get lightningDidPay;

  /// No description provided for @lightningDidPayText.
  ///
  /// In en, this message translates to:
  /// **'If yes, Teili records that you paid {name} {amount}. The balances then update for everyone in the group.'**
  String lightningDidPayText(String name, String amount);

  /// No description provided for @lightningYesPaid.
  ///
  /// In en, this message translates to:
  /// **'Yes, paid'**
  String get lightningYesPaid;

  /// No description provided for @lightningRecorded.
  ///
  /// In en, this message translates to:
  /// **'Recorded that you paid {name} {amount}'**
  String lightningRecorded(String name, String amount);

  /// No description provided for @activityCreatedGroup.
  ///
  /// In en, this message translates to:
  /// **'{who} created the group'**
  String activityCreatedGroup(String who);

  /// No description provided for @activityRenamedGroup.
  ///
  /// In en, this message translates to:
  /// **'{who} renamed the group'**
  String activityRenamedGroup(String who);

  /// No description provided for @activityJoined.
  ///
  /// In en, this message translates to:
  /// **'{who} joined'**
  String activityJoined(String who);

  /// No description provided for @activityJoinedInvited.
  ///
  /// In en, this message translates to:
  /// **'{who} joined, invited by {inviter}'**
  String activityJoinedInvited(String who, String inviter);

  /// No description provided for @activityChangedName.
  ///
  /// In en, this message translates to:
  /// **'{who} changed their name'**
  String activityChangedName(String who);

  /// No description provided for @activityRemovedLightning.
  ///
  /// In en, this message translates to:
  /// **'{who} removed their Lightning address'**
  String activityRemovedLightning(String who);

  /// No description provided for @activitySetLightning.
  ///
  /// In en, this message translates to:
  /// **'{who} set their Lightning address to {address}'**
  String activitySetLightning(String who, String address);

  /// No description provided for @activityLeft.
  ///
  /// In en, this message translates to:
  /// **'{who} left'**
  String activityLeft(String who);

  /// No description provided for @activitySyncWlan.
  ///
  /// In en, this message translates to:
  /// **'{who} set sync to Wi-Fi only'**
  String activitySyncWlan(String who);

  /// No description provided for @activitySyncNostr.
  ///
  /// In en, this message translates to:
  /// **'{who} set sync to Nostr Relay'**
  String activitySyncNostr(String who);

  /// No description provided for @activityPaid.
  ///
  /// In en, this message translates to:
  /// **'{from} paid {to} {amount}'**
  String activityPaid(String from, String to, String amount);

  /// No description provided for @activityAdded.
  ///
  /// In en, this message translates to:
  /// **'{who} added {title} ({amount})'**
  String activityAdded(String who, String title, String amount);

  /// No description provided for @activityDeleted.
  ///
  /// In en, this message translates to:
  /// **'{who} deleted {title} ({amount})'**
  String activityDeleted(String who, String title, String amount);

  /// No description provided for @activityEdited.
  ///
  /// In en, this message translates to:
  /// **'{who} edited {title}'**
  String activityEdited(String who, String title);

  /// No description provided for @activityEditedChanges.
  ///
  /// In en, this message translates to:
  /// **'{who} edited {title}: {changes}'**
  String activityEditedChanges(String who, String title, String changes);

  /// No description provided for @changeRenamedFrom.
  ///
  /// In en, this message translates to:
  /// **'renamed from {title}'**
  String changeRenamedFrom(String title);

  /// No description provided for @changeAmount.
  ///
  /// In en, this message translates to:
  /// **'amount {from} to {to}'**
  String changeAmount(String from, String to);

  /// No description provided for @changePaidBy.
  ///
  /// In en, this message translates to:
  /// **'paid by {name}'**
  String changePaidBy(String name);

  /// No description provided for @changeAdded.
  ///
  /// In en, this message translates to:
  /// **'added {names}'**
  String changeAdded(String names);

  /// No description provided for @changeRemoved.
  ///
  /// In en, this message translates to:
  /// **'removed {names}'**
  String changeRemoved(String names);

  /// No description provided for @changeSplitEqually.
  ///
  /// In en, this message translates to:
  /// **'split equally'**
  String get changeSplitEqually;

  /// No description provided for @changeSplitByPercentage.
  ///
  /// In en, this message translates to:
  /// **'split by percentage'**
  String get changeSplitByPercentage;

  /// No description provided for @changeNewPercentages.
  ///
  /// In en, this message translates to:
  /// **'new percentages'**
  String get changeNewPercentages;

  /// No description provided for @changeDate.
  ///
  /// In en, this message translates to:
  /// **'date {day}'**
  String changeDate(String day);

  /// No description provided for @newsChannelName.
  ///
  /// In en, this message translates to:
  /// **'New bills'**
  String get newsChannelName;

  /// No description provided for @newsChannelDescription.
  ///
  /// In en, this message translates to:
  /// **'Bills and members added by others'**
  String get newsChannelDescription;

  /// No description provided for @newsAdded.
  ///
  /// In en, this message translates to:
  /// **'{who} added {title}'**
  String newsAdded(String who, String title);

  /// No description provided for @newsAddedAmount.
  ///
  /// In en, this message translates to:
  /// **'{who} added {title} ({amount})'**
  String newsAddedAmount(String who, String title, String amount);

  /// No description provided for @newsABill.
  ///
  /// In en, this message translates to:
  /// **'a bill'**
  String get newsABill;

  /// No description provided for @newsChangedBill.
  ///
  /// In en, this message translates to:
  /// **'{who} changed a bill'**
  String newsChangedBill(String who);

  /// No description provided for @newsDeletedBill.
  ///
  /// In en, this message translates to:
  /// **'{who} deleted a bill'**
  String newsDeletedBill(String who);

  /// No description provided for @newsChanges.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, other{{count} changes: {lines}}}'**
  String newsChanges(int count, String lines);

  /// No description provided for @paymentTitle.
  ///
  /// In en, this message translates to:
  /// **'Record payment'**
  String get paymentTitle;

  /// No description provided for @paymentEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit payment'**
  String get paymentEditTitle;

  /// No description provided for @paymentFrom.
  ///
  /// In en, this message translates to:
  /// **'Paid by'**
  String get paymentFrom;

  /// No description provided for @paymentTo.
  ///
  /// In en, this message translates to:
  /// **'Paid to'**
  String get paymentTo;

  /// No description provided for @paymentDate.
  ///
  /// In en, this message translates to:
  /// **'Date of the payment'**
  String get paymentDate;

  /// No description provided for @paymentEnterAmount.
  ///
  /// In en, this message translates to:
  /// **'Enter an amount'**
  String get paymentEnterAmount;

  /// No description provided for @paymentSameMember.
  ///
  /// In en, this message translates to:
  /// **'Choose two different members'**
  String get paymentSameMember;

  /// No description provided for @paymentRestOpen.
  ///
  /// In en, this message translates to:
  /// **'{amount} stays open'**
  String paymentRestOpen(String amount);

  /// No description provided for @balancesPay.
  ///
  /// In en, this message translates to:
  /// **'Pay'**
  String get balancesPay;

  /// No description provided for @billSettledUp.
  ///
  /// In en, this message translates to:
  /// **'Settled up'**
  String get billSettledUp;

  /// No description provided for @billPartialPayment.
  ///
  /// In en, this message translates to:
  /// **'Partial payment'**
  String get billPartialPayment;

  /// No description provided for @billPayment.
  ///
  /// In en, this message translates to:
  /// **'Payment'**
  String get billPayment;

  /// No description provided for @billStillOpen.
  ///
  /// In en, this message translates to:
  /// **'{amount} still open'**
  String billStillOpen(String amount);

  /// No description provided for @billSettlementLine.
  ///
  /// In en, this message translates to:
  /// **'{from} → {to} · {title}'**
  String billSettlementLine(String from, String to, String title);

  /// No description provided for @homeSettledUp.
  ///
  /// In en, this message translates to:
  /// **'Settled up'**
  String get homeSettledUp;

  /// No description provided for @billSettlementPair.
  ///
  /// In en, this message translates to:
  /// **'{from} → {to}'**
  String billSettlementPair(String from, String to);

  /// No description provided for @paymentCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 payment} other{{count} payments}}'**
  String paymentCount(int count);

  /// No description provided for @membersManagedBy.
  ///
  /// In en, this message translates to:
  /// **'Managed by {names}'**
  String membersManagedBy(String names);

  /// No description provided for @membersAddManaged.
  ///
  /// In en, this message translates to:
  /// **'Add someone without the app'**
  String get membersAddManaged;

  /// No description provided for @managedAddExplanation.
  ///
  /// In en, this message translates to:
  /// **'For example a child or a grandparent. You enter their bills and payments for them. Once they have Teili, you can hand their place over to them.'**
  String get managedAddExplanation;

  /// No description provided for @managedNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get managedNameLabel;

  /// No description provided for @managedAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get managedAdd;

  /// No description provided for @managedRename.
  ///
  /// In en, this message translates to:
  /// **'Change name'**
  String get managedRename;

  /// No description provided for @managedAddGuardian.
  ///
  /// In en, this message translates to:
  /// **'Let someone manage {name} too'**
  String managedAddGuardian(String name);

  /// No description provided for @managedPickGuardian.
  ///
  /// In en, this message translates to:
  /// **'Who should manage {name} too?'**
  String managedPickGuardian(String name);

  /// No description provided for @managedNoOneToAdd.
  ///
  /// In en, this message translates to:
  /// **'Everyone in the group already manages {name}.'**
  String managedNoOneToAdd(String name);

  /// No description provided for @managedStepDown.
  ///
  /// In en, this message translates to:
  /// **'Stop managing {name}'**
  String managedStepDown(String name);

  /// No description provided for @managedLastGuardian.
  ///
  /// In en, this message translates to:
  /// **'Only you manage {name}. Let someone else manage {name} too before you stop.'**
  String managedLastGuardian(String name);

  /// No description provided for @managedHandOver.
  ///
  /// In en, this message translates to:
  /// **'Hand over to {name}'**
  String managedHandOver(String name);

  /// No description provided for @managedHandoverExplanation.
  ///
  /// In en, this message translates to:
  /// **'Once {name} has Teili, they tap Join a group and scan this code, or tap the link you share with them. That way they join with their own phone and take over their bills and balance. The code works only once and stops working when you show a new one, so show it to {name} only.'**
  String managedHandoverExplanation(String name);

  /// No description provided for @claimTitle.
  ///
  /// In en, this message translates to:
  /// **'Take over the place of {name}?'**
  String claimTitle(String name);

  /// No description provided for @claimExplanation.
  ///
  /// In en, this message translates to:
  /// **'You join {group} with this phone and take over the bills and balance of {name}.'**
  String claimExplanation(String group, String name);

  /// No description provided for @claimKeepName.
  ///
  /// In en, this message translates to:
  /// **'Keep the name {name}'**
  String claimKeepName(String name);

  /// No description provided for @claimConfirm.
  ///
  /// In en, this message translates to:
  /// **'Take over'**
  String get claimConfirm;

  /// No description provided for @claimAlreadyMember.
  ///
  /// In en, this message translates to:
  /// **'You are or were in this group already, so you can\'t take over another place in it.'**
  String get claimAlreadyMember;

  /// No description provided for @claimTaken.
  ///
  /// In en, this message translates to:
  /// **'This place was already taken over.'**
  String get claimTaken;

  /// No description provided for @claimCodeInvalid.
  ///
  /// In en, this message translates to:
  /// **'This code no longer works. Ask for a new one.'**
  String get claimCodeInvalid;

  /// No description provided for @claimPending.
  ///
  /// In en, this message translates to:
  /// **'The takeover completes at your next sync with a member.'**
  String get claimPending;

  /// No description provided for @claimDone.
  ///
  /// In en, this message translates to:
  /// **'You took over the place of {name}.'**
  String claimDone(String name);

  /// No description provided for @activityAddedManaged.
  ///
  /// In en, this message translates to:
  /// **'{who} added {name}, who has no app'**
  String activityAddedManaged(String who, String name);

  /// No description provided for @activityRenamedManaged.
  ///
  /// In en, this message translates to:
  /// **'{who} renamed {name}'**
  String activityRenamedManaged(String who, String name);

  /// No description provided for @activityGuardianAdded.
  ///
  /// In en, this message translates to:
  /// **'{who} let {guardian} manage {name} too'**
  String activityGuardianAdded(String who, String guardian, String name);

  /// No description provided for @activityGuardianRemoved.
  ///
  /// In en, this message translates to:
  /// **'{who} stopped managing {name}'**
  String activityGuardianRemoved(String who, String name);

  /// No description provided for @activityHandover.
  ///
  /// In en, this message translates to:
  /// **'{who} showed {name} a hand-over code'**
  String activityHandover(String who, String name);

  /// No description provided for @activityClaimed.
  ///
  /// In en, this message translates to:
  /// **'{who} now uses Teili on their own phone'**
  String activityClaimed(String who);

  /// No description provided for @activityCategoryAdded.
  ///
  /// In en, this message translates to:
  /// **'{who} added the category {name}'**
  String activityCategoryAdded(String who, String name);

  /// No description provided for @activityCategoryRenamed.
  ///
  /// In en, this message translates to:
  /// **'{who} renamed the category {from} to {to}'**
  String activityCategoryRenamed(String who, String from, String to);

  /// No description provided for @changeNoCategory.
  ///
  /// In en, this message translates to:
  /// **'no category'**
  String get changeNoCategory;

  /// No description provided for @changeCategory.
  ///
  /// In en, this message translates to:
  /// **'category {name}'**
  String changeCategory(String name);

  /// No description provided for @expenseCategory.
  ///
  /// In en, this message translates to:
  /// **'Category (optional)'**
  String get expenseCategory;

  /// No description provided for @categoryAdd.
  ///
  /// In en, this message translates to:
  /// **'Add category “{name}”'**
  String categoryAdd(String name);

  /// No description provided for @categoryClear.
  ///
  /// In en, this message translates to:
  /// **'Remove category'**
  String get categoryClear;

  /// No description provided for @groupCategories.
  ///
  /// In en, this message translates to:
  /// **'Categories'**
  String get groupCategories;

  /// No description provided for @categoriesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No categories yet. Add one with + or when you add a bill.'**
  String get categoriesEmpty;

  /// No description provided for @categoryRename.
  ///
  /// In en, this message translates to:
  /// **'Rename category'**
  String get categoryRename;

  /// No description provided for @categoryMergeTitle.
  ///
  /// In en, this message translates to:
  /// **'Merge categories?'**
  String get categoryMergeTitle;

  /// No description provided for @categoryMergeText.
  ///
  /// In en, this message translates to:
  /// **'There is already a category {name}. The bills of both will then be in {name}.'**
  String categoryMergeText(String name);

  /// No description provided for @categoryMerge.
  ///
  /// In en, this message translates to:
  /// **'Merge'**
  String get categoryMerge;

  /// No description provided for @billsSearch.
  ///
  /// In en, this message translates to:
  /// **'Search bills'**
  String get billsSearch;

  /// No description provided for @billsSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Description, person, category or amount'**
  String get billsSearchHint;

  /// No description provided for @billsAllCategories.
  ///
  /// In en, this message translates to:
  /// **'All categories'**
  String get billsAllCategories;

  /// No description provided for @billsNoMatch.
  ///
  /// In en, this message translates to:
  /// **'No bill matches your search.'**
  String get billsNoMatch;

  /// No description provided for @billsSearchClose.
  ///
  /// In en, this message translates to:
  /// **'Close search'**
  String get billsSearchClose;

  /// No description provided for @managedRemoveGuardian.
  ///
  /// In en, this message translates to:
  /// **'Stop someone managing {name}'**
  String managedRemoveGuardian(String name);

  /// No description provided for @managedPickRemove.
  ///
  /// In en, this message translates to:
  /// **'Who should no longer manage {name}?'**
  String managedPickRemove(String name);

  /// No description provided for @managedRemoveTitle.
  ///
  /// In en, this message translates to:
  /// **'Stop {guardian} managing {name}?'**
  String managedRemoveTitle(String guardian, String name);

  /// No description provided for @managedRemoveText.
  ///
  /// In en, this message translates to:
  /// **'{guardian} stays in the group and all bills stay as they are. {guardian} just can\'t change {name} or hand {name} over any more.'**
  String managedRemoveText(String guardian, String name);

  /// No description provided for @managedRemoveConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get managedRemoveConfirm;

  /// No description provided for @activityGuardianRemovedBy.
  ///
  /// In en, this message translates to:
  /// **'{who} no longer lets {guardian} manage {name}'**
  String activityGuardianRemovedBy(String who, String guardian, String name);

  /// No description provided for @newsGuardianAdded.
  ///
  /// In en, this message translates to:
  /// **'{who} lets you manage {name} too'**
  String newsGuardianAdded(String who, String name);

  /// No description provided for @newsGuardianRemoved.
  ///
  /// In en, this message translates to:
  /// **'{who} no longer lets you manage {name}'**
  String newsGuardianRemoved(String who, String name);

  /// No description provided for @receiptScan.
  ///
  /// In en, this message translates to:
  /// **'Scan receipt'**
  String get receiptScan;

  /// No description provided for @receiptTakePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take a photo'**
  String get receiptTakePhoto;

  /// No description provided for @receiptFromGallery.
  ///
  /// In en, this message translates to:
  /// **'Choose from gallery'**
  String get receiptFromGallery;

  /// No description provided for @receiptReading.
  ///
  /// In en, this message translates to:
  /// **'Reading the receipt on this phone'**
  String get receiptReading;

  /// No description provided for @receiptFilled.
  ///
  /// In en, this message translates to:
  /// **'Filled in from the receipt. Please check before saving.'**
  String get receiptFilled;

  /// No description provided for @receiptNoTotal.
  ///
  /// In en, this message translates to:
  /// **'No total found on this receipt. Try a sharper photo with the whole receipt in view.'**
  String get receiptNoTotal;

  /// No description provided for @receiptCheck.
  ///
  /// In en, this message translates to:
  /// **'From the receipt, please check'**
  String get receiptCheck;

  /// No description provided for @receiptNoCamera.
  ///
  /// In en, this message translates to:
  /// **'Teili can\'t use the camera. You can allow it in the Android settings.'**
  String get receiptNoCamera;

  /// No description provided for @homeAboutTeili.
  ///
  /// In en, this message translates to:
  /// **'About Teili'**
  String get homeAboutTeili;

  /// No description provided for @activityCategoryRemoved.
  ///
  /// In en, this message translates to:
  /// **'{who} removed the category {name}'**
  String activityCategoryRemoved(String who, String name);

  /// No description provided for @categoryNew.
  ///
  /// In en, this message translates to:
  /// **'Add category'**
  String get categoryNew;

  /// No description provided for @categoryName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get categoryName;

  /// No description provided for @categoryExists.
  ///
  /// In en, this message translates to:
  /// **'There is already a category {name}.'**
  String categoryExists(String name);

  /// No description provided for @categoryActions.
  ///
  /// In en, this message translates to:
  /// **'More for {name}'**
  String categoryActions(String name);

  /// No description provided for @categoryRenameAction.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get categoryRenameAction;

  /// No description provided for @categoryMergeInto.
  ///
  /// In en, this message translates to:
  /// **'Merge into…'**
  String get categoryMergeInto;

  /// No description provided for @categoryMergePick.
  ///
  /// In en, this message translates to:
  /// **'Merge {name} into'**
  String categoryMergePick(String name);

  /// No description provided for @categoryMergeMoves.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{{name} has no bills. It is merged into {target}.} =1{1 bill moves from {name} to {target}.} other{{count} bills move from {name} to {target}.}}'**
  String categoryMergeMoves(int count, String name, String target);

  /// No description provided for @categoryRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get categoryRemove;

  /// No description provided for @categoryRemoveTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}?'**
  String categoryRemoveTitle(String name);

  /// No description provided for @categoryRemoveText.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No bill is in this category.} =1{The 1 bill in it stays, just without a category.} other{The {count} bills in it stay, just without a category.}}'**
  String categoryRemoveText(int count);

  /// No description provided for @receiptFromPdf.
  ///
  /// In en, this message translates to:
  /// **'Choose PDF'**
  String get receiptFromPdf;

  /// No description provided for @receiptPdfLocked.
  ///
  /// In en, this message translates to:
  /// **'This PDF is protected with a password, so Teili can\'t read it.'**
  String get receiptPdfLocked;

  /// No description provided for @receiptPdfBroken.
  ///
  /// In en, this message translates to:
  /// **'Teili can\'t open this PDF. It may be damaged.'**
  String get receiptPdfBroken;

  /// No description provided for @receiptNoPicker.
  ///
  /// In en, this message translates to:
  /// **'No app to choose a PDF was found on this phone.'**
  String get receiptNoPicker;

  /// No description provided for @activityGroupStyled.
  ///
  /// In en, this message translates to:
  /// **'{who} changed the look of the group'**
  String activityGroupStyled(String who);

  /// No description provided for @activityGroupPictureSet.
  ///
  /// In en, this message translates to:
  /// **'{who} changed the group picture'**
  String activityGroupPictureSet(String who);

  /// No description provided for @activityGroupPictureRemoved.
  ///
  /// In en, this message translates to:
  /// **'{who} removed the group picture'**
  String activityGroupPictureRemoved(String who);

  /// No description provided for @groupColorBlue.
  ///
  /// In en, this message translates to:
  /// **'Blue'**
  String get groupColorBlue;

  /// No description provided for @groupColorTeal.
  ///
  /// In en, this message translates to:
  /// **'Teal'**
  String get groupColorTeal;

  /// No description provided for @groupColorGreen.
  ///
  /// In en, this message translates to:
  /// **'Green'**
  String get groupColorGreen;

  /// No description provided for @groupColorAmber.
  ///
  /// In en, this message translates to:
  /// **'Yellow'**
  String get groupColorAmber;

  /// No description provided for @groupColorOrange.
  ///
  /// In en, this message translates to:
  /// **'Orange'**
  String get groupColorOrange;

  /// No description provided for @groupColorRed.
  ///
  /// In en, this message translates to:
  /// **'Coral'**
  String get groupColorRed;

  /// No description provided for @groupColorPink.
  ///
  /// In en, this message translates to:
  /// **'Rose'**
  String get groupColorPink;

  /// No description provided for @groupColorPurple.
  ///
  /// In en, this message translates to:
  /// **'Purple'**
  String get groupColorPurple;

  /// No description provided for @groupColorMint.
  ///
  /// In en, this message translates to:
  /// **'Mint'**
  String get groupColorMint;

  /// No description provided for @groupColorSky.
  ///
  /// In en, this message translates to:
  /// **'Sky'**
  String get groupColorSky;

  /// No description provided for @groupColorSlate.
  ///
  /// In en, this message translates to:
  /// **'Slate'**
  String get groupColorSlate;

  /// No description provided for @groupColorPlum.
  ///
  /// In en, this message translates to:
  /// **'Plum'**
  String get groupColorPlum;

  /// No description provided for @groupColorSand.
  ///
  /// In en, this message translates to:
  /// **'Sand'**
  String get groupColorSand;

  /// No description provided for @groupColorLime.
  ///
  /// In en, this message translates to:
  /// **'Lime'**
  String get groupColorLime;

  /// No description provided for @groupLook.
  ///
  /// In en, this message translates to:
  /// **'Look and picture'**
  String get groupLook;

  /// No description provided for @groupLookColor.
  ///
  /// In en, this message translates to:
  /// **'Colour'**
  String get groupLookColor;

  /// No description provided for @groupLookIcon.
  ///
  /// In en, this message translates to:
  /// **'Icon'**
  String get groupLookIcon;

  /// No description provided for @groupLookColorAuto.
  ///
  /// In en, this message translates to:
  /// **'Automatic colour'**
  String get groupLookColorAuto;

  /// No description provided for @groupIconAutomatic.
  ///
  /// In en, this message translates to:
  /// **'Automatic'**
  String get groupIconAutomatic;

  /// No description provided for @groupIconAutomaticNow.
  ///
  /// In en, this message translates to:
  /// **'Fits the group name, now {icon}'**
  String groupIconAutomaticNow(String icon);

  /// No description provided for @groupIconChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose an icon'**
  String get groupIconChoose;

  /// No description provided for @groupIconSearch.
  ///
  /// In en, this message translates to:
  /// **'Search in English or German'**
  String get groupIconSearch;

  /// No description provided for @groupIconSearchClear.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get groupIconSearchClear;

  /// No description provided for @groupIconNoneFound.
  ///
  /// In en, this message translates to:
  /// **'No icon found for \"{query}\". Try another word in English or German.'**
  String groupIconNoneFound(String query);

  /// No description provided for @groupIconResults.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 icon} other{{count} icons}}'**
  String groupIconResults(int count);

  /// No description provided for @iconSectionTravel.
  ///
  /// In en, this message translates to:
  /// **'Travel and places'**
  String get iconSectionTravel;

  /// No description provided for @iconSectionHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get iconSectionHome;

  /// No description provided for @iconSectionFood.
  ///
  /// In en, this message translates to:
  /// **'Food and drink'**
  String get iconSectionFood;

  /// No description provided for @iconSectionSports.
  ///
  /// In en, this message translates to:
  /// **'Sports'**
  String get iconSectionSports;

  /// No description provided for @iconSectionHobbies.
  ///
  /// In en, this message translates to:
  /// **'Hobbies and games'**
  String get iconSectionHobbies;

  /// No description provided for @iconSectionNature.
  ///
  /// In en, this message translates to:
  /// **'Nature and animals'**
  String get iconSectionNature;

  /// No description provided for @iconSectionVehicles.
  ///
  /// In en, this message translates to:
  /// **'Vehicles'**
  String get iconSectionVehicles;

  /// No description provided for @iconSectionEvents.
  ///
  /// In en, this message translates to:
  /// **'Events and people'**
  String get iconSectionEvents;

  /// No description provided for @iconSectionWork.
  ///
  /// In en, this message translates to:
  /// **'Work and school'**
  String get iconSectionWork;

  /// No description provided for @iconSectionHealth.
  ///
  /// In en, this message translates to:
  /// **'Health and shopping'**
  String get iconSectionHealth;

  /// No description provided for @iconSectionMusic.
  ///
  /// In en, this message translates to:
  /// **'Music and media'**
  String get iconSectionMusic;

  /// No description provided for @iconSectionMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get iconSectionMore;

  /// No description provided for @groupPicture.
  ///
  /// In en, this message translates to:
  /// **'Background picture'**
  String get groupPicture;

  /// No description provided for @groupPictureShared.
  ///
  /// In en, this message translates to:
  /// **'Everyone in the group sees this picture. It is made smaller and sent encrypted, like the bills.'**
  String get groupPictureShared;

  /// No description provided for @groupPictureTooBig.
  ///
  /// In en, this message translates to:
  /// **'This picture could not be made small enough. Please choose another one.'**
  String get groupPictureTooBig;

  /// No description provided for @groupPictureRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove picture'**
  String get groupPictureRemove;

  /// No description provided for @groupStatTotal.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get groupStatTotal;

  /// No description provided for @groupStatToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get groupStatToday;

  /// No description provided for @groupStatYouOwe.
  ///
  /// In en, this message translates to:
  /// **'You owe'**
  String get groupStatYouOwe;

  /// No description provided for @groupStatOwed.
  ///
  /// In en, this message translates to:
  /// **'You get'**
  String get groupStatOwed;

  /// No description provided for @groupTabStats.
  ///
  /// In en, this message translates to:
  /// **'Statistics'**
  String get groupTabStats;

  /// No description provided for @statsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No bills yet, so there is nothing to count. Add a bill and its figures show up here.'**
  String get statsEmpty;

  /// No description provided for @statsBills.
  ///
  /// In en, this message translates to:
  /// **'Bills'**
  String get statsBills;

  /// No description provided for @statsTopDay.
  ///
  /// In en, this message translates to:
  /// **'Most expensive day'**
  String get statsTopDay;

  /// No description provided for @statsUnusualDates.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 bill is dated more than 10 years from today, so it is left out of the chart, the average and the most expensive day.} other{{count} bills are dated more than 10 years from today, so they are left out of the chart, the average and the most expensive day.}}'**
  String statsUnusualDates(int count);

  /// No description provided for @statsAveragePerDay.
  ///
  /// In en, this message translates to:
  /// **'Average per day'**
  String get statsAveragePerDay;

  /// No description provided for @statsAveragePerDaySpoken.
  ///
  /// In en, this message translates to:
  /// **'Average per day'**
  String get statsAveragePerDaySpoken;

  /// No description provided for @statsAveragePerMonth.
  ///
  /// In en, this message translates to:
  /// **'Average per month'**
  String get statsAveragePerMonth;

  /// No description provided for @statsAveragePerMonthSpoken.
  ///
  /// In en, this message translates to:
  /// **'Average per month'**
  String get statsAveragePerMonthSpoken;

  /// No description provided for @statsByDay.
  ///
  /// In en, this message translates to:
  /// **'Spending by day in {currency}'**
  String statsByDay(String currency);

  /// No description provided for @statsByMonth.
  ///
  /// In en, this message translates to:
  /// **'Spending by month in {currency}'**
  String statsByMonth(String currency);

  /// No description provided for @statsByCategory.
  ///
  /// In en, this message translates to:
  /// **'By category'**
  String get statsByCategory;

  /// No description provided for @statsNoCategory.
  ///
  /// In en, this message translates to:
  /// **'No category'**
  String get statsNoCategory;

  /// No description provided for @statsByPerson.
  ///
  /// In en, this message translates to:
  /// **'By person'**
  String get statsByPerson;

  /// No description provided for @statsPersonNote.
  ///
  /// In en, this message translates to:
  /// **'The share is what each person\'s part of the bills came to. Paid is what they paid for the group.'**
  String get statsPersonNote;

  /// No description provided for @statsShare.
  ///
  /// In en, this message translates to:
  /// **'Share {amount}'**
  String statsShare(String amount);

  /// No description provided for @statsPaid.
  ///
  /// In en, this message translates to:
  /// **'Paid {amount}'**
  String statsPaid(String amount);

  /// No description provided for @statsBillCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 bill} other{{count} bills}}'**
  String statsBillCount(int count);

  /// No description provided for @homeSortGroups.
  ///
  /// In en, this message translates to:
  /// **'Sort groups'**
  String get homeSortGroups;

  /// No description provided for @homeSortLatest.
  ///
  /// In en, this message translates to:
  /// **'Latest change'**
  String get homeSortLatest;

  /// No description provided for @homeSortName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get homeSortName;

  /// No description provided for @homeSortFavorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get homeSortFavorites;

  /// No description provided for @groupFavorite.
  ///
  /// In en, this message translates to:
  /// **'Favorite'**
  String get groupFavorite;

  /// No description provided for @groupFavoriteAdd.
  ///
  /// In en, this message translates to:
  /// **'Add to favorites'**
  String get groupFavoriteAdd;

  /// No description provided for @groupFavoriteRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove from favorites'**
  String get groupFavoriteRemove;

  /// No description provided for @groupFavoriteAdded.
  ///
  /// In en, this message translates to:
  /// **'Added to favorites'**
  String get groupFavoriteAdded;

  /// No description provided for @groupFavoriteRemoved.
  ///
  /// In en, this message translates to:
  /// **'Removed from favorites'**
  String get groupFavoriteRemoved;

  /// No description provided for @identityBackup.
  ///
  /// In en, this message translates to:
  /// **'Back up to a file'**
  String get identityBackup;

  /// No description provided for @identityBackupNever.
  ///
  /// In en, this message translates to:
  /// **'Not backed up yet'**
  String get identityBackupNever;

  /// No description provided for @identityBackupLast.
  ///
  /// In en, this message translates to:
  /// **'Last backup on {date}'**
  String identityBackupLast(String date);

  /// No description provided for @identityRestoreFile.
  ///
  /// In en, this message translates to:
  /// **'Restore from a file'**
  String get identityRestoreFile;

  /// No description provided for @identityRestoreFileInfo.
  ///
  /// In en, this message translates to:
  /// **'Continue as the member of a backup, also without the old phone'**
  String get identityRestoreFileInfo;

  /// No description provided for @identityOtherPhone.
  ///
  /// In en, this message translates to:
  /// **'Another phone uses your identity too'**
  String get identityOtherPhone;

  /// No description provided for @identityOtherPhoneInfo.
  ///
  /// In en, this message translates to:
  /// **'Entries of yours from another phone clashed with this one. Use your identity on one phone only, or some entries can be missing on other phones. Tap to hide this.'**
  String get identityOtherPhoneInfo;

  /// No description provided for @backupIntro.
  ///
  /// In en, this message translates to:
  /// **'The file holds your identity, your favorites and your groups with all their bills and pictures. With it you can continue on a new phone even if this one is lost or broken. Keep it somewhere safe, such as on a USB stick or in your cloud. It is only stored where you put it.'**
  String get backupIntro;

  /// No description provided for @backupPasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Password for the backup'**
  String get backupPasswordTitle;

  /// No description provided for @backupPasswordInfo.
  ///
  /// In en, this message translates to:
  /// **'Nobody can recover a forgotten password, not even Teili. Anyone with the file and the password can act as you in your groups.'**
  String get backupPasswordInfo;

  /// No description provided for @backupPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get backupPassword;

  /// No description provided for @backupPasswordAgain.
  ///
  /// In en, this message translates to:
  /// **'Same password again'**
  String get backupPasswordAgain;

  /// No description provided for @backupSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get backupSave;

  /// No description provided for @backupSaved.
  ///
  /// In en, this message translates to:
  /// **'Backup saved'**
  String get backupSaved;

  /// No description provided for @backupSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'The backup could not be saved. Try another place.'**
  String get backupSaveFailed;

  /// No description provided for @backupWrongPassword.
  ///
  /// In en, this message translates to:
  /// **'Wrong password. Try again.'**
  String get backupWrongPassword;

  /// No description provided for @backupDamaged.
  ///
  /// In en, this message translates to:
  /// **'This backup is damaged and cannot be read. Nothing was changed.'**
  String get backupDamaged;

  /// No description provided for @backupNotBackup.
  ///
  /// In en, this message translates to:
  /// **'This file is no Teili backup. Nothing was changed.'**
  String get backupNotBackup;

  /// No description provided for @backupNewer.
  ///
  /// In en, this message translates to:
  /// **'This backup is from a newer version of Teili. Update Teili and try again. Nothing was changed.'**
  String get backupNewer;

  /// No description provided for @backupReadFailed.
  ///
  /// In en, this message translates to:
  /// **'The file could not be read. Nothing was changed.'**
  String get backupReadFailed;

  /// No description provided for @backupBlocked.
  ///
  /// In en, this message translates to:
  /// **'This phone already has groups of another member. A backup of someone else can only be restored before the first group. Nothing was changed.'**
  String get backupBlocked;

  /// No description provided for @backupRestoreTitle.
  ///
  /// In en, this message translates to:
  /// **'Restore this backup?'**
  String get backupRestoreTitle;

  /// No description provided for @backupReplaceText.
  ///
  /// In en, this message translates to:
  /// **'You continue as {name} with {groups} from the backup of {date}. Your avatar and name on this phone are replaced. Bills you added after that day come back only if another member or a relay still has them.'**
  String backupReplaceText(String name, String groups, String date);

  /// No description provided for @backupMergeText.
  ///
  /// In en, this message translates to:
  /// **'This backup of {date} is of you. Groups and bills missing on this phone are added from it. Nothing is removed.'**
  String backupMergeText(String date);

  /// No description provided for @backupRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get backupRestore;

  /// No description provided for @backupRestored.
  ///
  /// In en, this message translates to:
  /// **'Backup restored'**
  String get backupRestored;

  /// No description provided for @backupRestoredCatchingUp.
  ///
  /// In en, this message translates to:
  /// **'Backup restored. Your groups catch up with the others before you can change anything.'**
  String get backupRestoredCatchingUp;

  /// No description provided for @groupCatchingUp.
  ///
  /// In en, this message translates to:
  /// **'This group came back from a backup. You can change it again once this phone has synced with another member\'s phone or found your newer entries on a relay. Otherwise bills you added after the backup could clash with new ones.'**
  String get groupCatchingUp;

  /// No description provided for @groupWriteAnyway.
  ///
  /// In en, this message translates to:
  /// **'Change anyway'**
  String get groupWriteAnyway;

  /// No description provided for @groupWriteAnywayTitle.
  ///
  /// In en, this message translates to:
  /// **'Change the group anyway?'**
  String get groupWriteAnywayTitle;

  /// No description provided for @groupWriteAnywayText.
  ///
  /// In en, this message translates to:
  /// **'No other member\'s phone has been reached since the restore. If you added bills or payments on your old phone after the backup and another member already has them, one of them or a new entry can stay missing on some phones. Only do this if nobody else uses the group any more or you added nothing after the backup.'**
  String get groupWriteAnywayText;

  /// No description provided for @joinCatchingUp.
  ///
  /// In en, this message translates to:
  /// **'This group came back from a backup and has not reached another member yet. Try again when you are near the person who invited you.'**
  String get joinCatchingUp;

  /// No description provided for @backupMemory.
  ///
  /// In en, this message translates to:
  /// **'This phone has too little free memory for the backup. Close other apps and try again.'**
  String get backupMemory;

  /// No description provided for @backupVerifyFailed.
  ///
  /// In en, this message translates to:
  /// **'The backup could not be read back from where it was saved, so it may be incomplete. Try another place.'**
  String get backupVerifyFailed;

  /// No description provided for @backupDropped.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 entry in the backup had a wrong signature and was left out.} other{{count} entries in the backup had a wrong signature and were left out.}}'**
  String backupDropped(int count);

  /// No description provided for @identityRestoreUnfinished.
  ///
  /// In en, this message translates to:
  /// **'A restore from a file was cut short. Restore the same file again to finish it.'**
  String get identityRestoreUnfinished;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['de', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
