import 'dart:async';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Locale;
import 'package:teili/background/news.dart';
import 'package:teili/core/events.dart';
import 'package:teili/core/group_replica.dart';
import 'package:teili/core/identity.dart';
import 'package:teili/core/identity_move.dart';
import 'package:teili/core/lightning.dart';
import 'package:teili/l10n/app_localizations.dart';
import 'package:teili/state/app_controller.dart';
import 'package:teili/storage/group_store.dart';
import 'package:teili/storage/identity_store.dart';
import 'package:teili/storage/settings_store.dart';
import 'package:teili/ui/activity_text.dart';

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  late Identity alice;
  late Identity bob;
  late GroupReplica g;

  Future<void> setUpGroup() async {
    alice = await Identity.generate();
    bob = await Identity.generate();
    g = await GroupReplica.found(
      creator: alice,
      name: 'Lisbon',
      creatorName: 'Alice',
    );
    await g.append(bob, EventType.memberJoined, {
      'name': 'Bob',
      'invitedBy': alice.publicKeyHex,
    }, minLamport: g.maxLamport + 1);
  }

  Future<void> pay({String title = ''}) =>
      g.append(bob, EventType.expenseAdded, {
        'expenseId': 'p1',
        'title': title,
        'amount': 1250,
        'payer': bob.publicKeyHex,
        'participants': [alice.publicKeyHex],
        'date': 0,
        'settlement': true,
      });

  Future<void> bill() => g.append(alice, EventType.expenseAdded, {
    'expenseId': 'b1',
    'title': 'Dinner',
    'amount': 4000,
    'payer': alice.publicKeyHex,
    'participants': [alice.publicKeyHex, bob.publicKeyHex]..sort(),
    'date': 0,
  });

  test('payments are not offered to someone who joins later', () async {
    await setUpGroup();
    await bill();
    await pay();
    final carol = await Identity.generate();
    await g.append(carol, EventType.memberJoined, {
      'name': 'Carol',
      'invitedBy': alice.publicKeyHex,
    }, minLamport: g.maxLamport + 1);
    expect(g.state.earlierBillsWithout(carol.publicKeyHex).map((e) => e.id), [
      'b1',
    ]);
  });

  test(
    'a payment without a title is named in history and notifications',
    () async {
      await setUpGroup();
      final local = GroupReplica.fromJson(g.toJson());
      await pay();
      final p = g.state.expense('p1')!;
      expect(expenseTitle(p, g.state, en), 'Bob paid Alice');
      await g.append(alice, EventType.expenseDeleted, {'expenseId': 'p1'});
      expect(
        describeActivity(g.state.history.last, g.state, en),
        'Alice deleted Bob paid Alice (12.50 EUR)',
      );
      final news = await newsFor(
        local,
        g.events.toList(),
        alice.publicKeyHex,
        {},
        en,
      );
      expect(news!.lines.first, 'Bob paid Alice 12.50 EUR');
    },
  );

  test('an edit cannot turn a bill into a payment or the other way', () async {
    await setUpGroup();
    await bill();
    await pay();
    // A flag in an edit is ignored.
    await g.append(alice, EventType.expenseEdited, {
      'expenseId': 'b1',
      'participants': [bob.publicKeyHex],
      'settlement': true,
    });
    expect(g.state.expense('b1')!.settlement, isFalse);
    expect(g.state.expense('b1')!.participants, [bob.publicKeyHex]);
    // A payment keeps one recipient; an edit adding a second is refused.
    await g.append(alice, EventType.expenseEdited, {
      'expenseId': 'p1',
      'participants': [alice.publicKeyHex, bob.publicKeyHex]..sort(),
    });
    final p = g.state.expense('p1')!;
    expect(p.settlement, isTrue);
    expect(p.participants, [alice.publicKeyHex]);
    await g.append(alice, EventType.expenseEdited, {
      'expenseId': 'p1',
      'settlement': false,
      'amount': 1000,
    });
    expect(g.state.expense('p1')!.settlement, isTrue);
    expect(g.state.expense('p1')!.amount, 1000);
  });

  test('a rejoin without an address clears the old one', () async {
    await setUpGroup();
    await g.append(bob, EventType.memberRenamed, {
      'name': 'Bob',
      'lightningAddress': 'bob@wallet.example',
    });
    await g.append(bob, EventType.memberLeft, {});
    await g.append(bob, EventType.memberJoined, {
      'name': 'Bob',
      'invitedBy': alice.publicKeyHex,
      'lightningAddress': '',
    }, minLamport: g.maxLamport + 1);
    expect(g.state.isActiveMember(bob.publicKeyHex), isTrue);
    expect(g.state.members[bob.publicKeyHex]!.lightningAddress, isNull);
  });

  test('invoice amounts are read from BOLT11', () {
    expect(invoiceMsat('lnbc405000n1test'), 40500000);
    expect(invoiceMsat('LNBC2500U1PVJLUEZ'), 250000000);
    expect(invoiceMsat('lnbc1m1abc'), 100000000);
    expect(invoiceMsat('lnbc2500p1abc'), 250);
    expect(invoiceMsat('lnbc2501p1abc'), isNull); // not whole msat
    expect(invoiceMsat('lnbc1abc'), isNull); // no amount
    expect(invoiceMsat('lntb10u1abc'), isNull); // testnet
    expect(invoiceMsat('lnbcrt10u1abc'), isNull); // regtest
  });

  test('an invoice for another amount is not handed on', () async {
    final pay = LightningPay(
      getJson: (uri) async => switch (uri.host) {
        'mempool.space' => {'EUR': 100000},
        _ when uri.path.contains('lnurlp') => {
          'tag': 'payRequest',
          'callback': 'https://wallet.example/cb',
          'minSendable': 1000,
          'maxSendable': 100000000000,
        },
        // Asked for 40,500 sats, the server bills ten times that.
        _ => {'pr': 'lnbc4050000n1test'},
      },
    );
    final p = await pay.prepare(
      target: 'bob@wallet.example',
      minor: 4050,
      currency: 'EUR',
    );
    expect(p.withAmount, isFalse);
    expect(p.uri.toString(), 'lightning:bob@wallet.example');
  });

  test('a server that stalls after the headers times out', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      req.response
        ..statusCode = 200
        ..write('{"tag":');
      await req.response.flush();
      // Never finishes the body.
    });
    addTearDown(() => server.close(force: true));
    final started = DateTime.now();
    await expectLater(
      httpGetJson(
        Uri.parse('http://127.0.0.1:${server.port}/'),
        timeout: const Duration(milliseconds: 500),
      ),
      throwsA(isA<TimeoutException>()),
    );
    expect(DateTime.now().difference(started).inSeconds, lessThan(5));
  });

  test('onion Lightning addresses are asked over http', () {
    expect(
      payTargetUrl('bob@abcdef.onion').toString(),
      'http://abcdef.onion/.well-known/lnurlp/bob',
    );
    expect(
      payTargetUrl('bob@wallet.example').toString(),
      'https://wallet.example/.well-known/lnurlp/bob',
    );
  });

  group('moving to a new phone', () {
    late Directory dir;
    late AppController app;
    setUp(() async {
      FlutterSecureStorage.setMockInitialValues({});
      dir = await Directory.systemTemp.createTemp('teili-fix');
      app = AppController(
        identityStore: const IdentityStore(),
        groupStore: GroupStore(dir),
        settingsStore: SettingsStore(dir),
        backgroundSync: false,
      )..me = await Identity.generate();
    });
    tearDown(() => dir.delete(recursive: true));

    test('takes the Lightning address along', () async {
      await app.setLightningAddress('me@wallet.example');
      final json = app.identityMove().toJson();
      expect(json['ln'], 'me@wallet.example');

      final fresh = AppController(
        identityStore: const IdentityStore(),
        groupStore: GroupStore(dir),
        settingsStore: SettingsStore(dir),
        backgroundSync: false,
      )..me = await Identity.generate();
      await const IdentityStore().setLightningAddress(null);
      await fresh.restoreIdentity(IdentityMove.fromJson(json));
      expect(fresh.lightningAddress, 'me@wallet.example');
      expect(
        await const IdentityStore().lightningAddress(),
        'me@wallet.example',
      );
    });

    test('older codes without an address still open', () async {
      final json = app.identityMove().toJson();
      expect(json.containsKey('ln'), isFalse);
      final move = IdentityMove.fromJson(json);
      expect(move.lightningAddress, isNull);
    });
  });
}
