import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:tabkin/l10n/app_localizations.dart';
import 'package:tabkin/ui/about_screen.dart';

void main() {
  testWidgets('About shows both donation addresses', (t) async {
    PackageInfo.setMockInitialValues(
      appName: 'Tabkin',
      packageName: 'com.trepnickkev.tabkin',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    );
    await t.pumpWidget(
      const MaterialApp(
        locale: Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: AboutScreen(),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text(AboutScreen.lnDonation), findsOneWidget);
    expect(find.text(AboutScreen.btcDonation), findsOneWidget);
    expect(
      AboutScreen.btcDonation,
      'bc1qcvm7vc3cqt3dazjj9pqvxdg0pxuxf3jtdaf5la',
    );
  });
}
