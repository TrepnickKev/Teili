import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:teili/core/bytes.dart';
import 'package:teili/core/invite.dart';
import 'package:teili/l10n/app_localizations.dart';
import 'package:teili/state/app_controller.dart' show JoinStep;
import 'package:teili/ui/join_progress.dart';
import 'package:teili/ui/qr_show_screen.dart' show fitsQrCode;

final key = List<int>.generate(32, (i) => i * 7 % 256);

Invite invite({String? address, List<String> relays = const []}) => Invite(
  groupId: 'g' * 32,
  groupName: 'Lisbon',
  groupKey: key,
  inviter: 'a' * 64,
  lamport: 3,
  address: address,
  relays: relays,
);

void main() {
  group('invite links', () {
    test('are https links with the invite only after the #', () {
      final link = invite().webLink();
      expect(link, startsWith('https://trepnickkev.github.io/Teili/join/#'));
      final uri = Uri.parse(link);
      expect(uri.path, '/Teili/join/');
      expect(uri.hasQuery, isFalse);
      expect(uri.fragment, startsWith('invite?d='));
      // The group key must never be in what a browser sends to the server.
      final sent = link.substring(0, link.indexOf('#'));
      expect(sent, Invite.webBase);
      expect(Invite.tryDecode(link)!.groupKey, key);
    });

    test('QR codes keep the teili:// form, which older versions read', () {
      final qr = invite().encode();
      expect(qr, startsWith('teili://invite?d='));
      final back = Invite.tryDecode(qr)!;
      expect(back.groupName, 'Lisbon');
      expect(back.groupKey, key);
      // Both forms carry the same invite.
      expect(Uri.parse(invite().webLink()).fragment, qr.substring(8));
    });

    test('also work without the trailing slash and with spaces', () {
      final frag = Uri.parse(invite().webLink()).fragment;
      final link = ' https://trepnickkev.github.io/Teili/join#$frag\n';
      expect(Invite.tryDecode(link)!.groupName, 'Lisbon');
    });

    test('are refused with the invite anywhere but after the #', () {
      final frag = Uri.parse(invite().webLink()).fragment;
      final d = frag.substring(frag.indexOf('d=') + 2);
      for (final bad in [
        'https://trepnickkev.github.io/Teili/join/?d=$d',
        'https://trepnickkev.github.io/Teili/join/invite?d=$d',
        'https://trepnickkev.github.io/Teili/join/?x=1#$frag',
        'http://trepnickkev.github.io/Teili/join/#$frag',
        'https://example.com/Teili/join/#$frag',
        'https://trepnickkev.github.io/Teili/other/#$frag',
        'https://trepnickkev.github.io/Teili/join/',
        'https://trepnickkev.github.io/Teili/join/#sync?d=$d',
      ]) {
        expect(Invite.tryDecode(bad), isNull, reason: bad);
      }
    });

    test('hand-over links work the same way', () {
      final link = Invite(
        groupId: 'g' * 32,
        groupName: 'Family',
        groupKey: key,
        inviter: 'a' * 64,
        lamport: 3,
        managedId: 'managed-1',
        managedName: 'Oma',
        token: toB64Url(List.filled(16, 1)),
      ).webLink();
      expect(link, startsWith('${Invite.webBase}#handover?d='));
      expect(Invite.tryDecode(link)!.managedName, 'Oma');
    });

    test('still fit a QR code with an address and three relays', () {
      final link = invite(
        address: '192.168.178.123:40404',
        relays: const [
          'wss://relay.damus.io',
          'wss://nos.lol',
          'wss://relay.primal.net',
        ],
      ).encode();
      expect(fitsQrCode(link), isTrue);
    });
  });

  group('join progress', () {
    Future<BuildContext> pumpHost(WidgetTester t) async {
      late BuildContext ctx;
      await t.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              ctx = context;
              return const Scaffold();
            },
          ),
        ),
      );
      return ctx;
    }

    testWidgets('shows each step and closes when the group is there', (
      t,
    ) async {
      final ctx = await pumpHost(t);
      final done = Completer<int>();
      late void Function(JoinStep) step;
      (int, bool)? result;
      runWithJoinProgress(ctx, 'Lisbon', (onStep) {
        step = onStep;
        return done.future;
      }, slowText: 'Slow.').then((r) => result = r);
      await t.pump();
      expect(find.text('Joining Lisbon'), findsOneWidget);
      expect(find.text('Getting ready to join.'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      step(JoinStep.nearby);
      await t.pump();
      expect(find.text('Looking for the inviting phone nearby.'), findsOne);
      step(JoinStep.relays);
      await t.pump();
      expect(find.text('Fetching the bills from the relays.'), findsOne);
      expect(find.text('Continue'), findsNothing);
      done.complete(7);
      await t.pumpAndSettle();
      expect(find.text('Joining Lisbon'), findsNothing);
      expect(result, (7, true));
    });

    testWidgets('offers to go on after a while, with the group added', (
      t,
    ) async {
      final ctx = await pumpHost(t);
      final done = Completer<int>();
      (int, bool)? result;
      runWithJoinProgress(
        ctx,
        'Lisbon',
        (_) => done.future,
        slowText: 'Slow.',
        slowAfter: const Duration(seconds: 12),
      ).then((r) => result = r);
      await t.pump(const Duration(seconds: 11));
      expect(find.text('Continue'), findsNothing);
      await t.pump(const Duration(seconds: 2));
      expect(find.text('Slow.'), findsOne);
      await t.tap(find.text('Continue'));
      await t.pumpAndSettle();
      expect(find.text('Joining Lisbon'), findsNothing);
      expect(result, isNull);
      done.complete(0);
      await t.pumpAndSettle();
      // Whoever went on is not taken into the group afterwards.
      expect(result, (0, false));
    });
  });
}
