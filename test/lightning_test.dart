import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tabkin/core/events.dart';
import 'package:tabkin/core/group_replica.dart';
import 'package:tabkin/core/identity.dart';
import 'package:tabkin/core/lightning.dart';
import 'package:tabkin/core/split.dart';
import 'package:tabkin/state/app_controller.dart';
import 'package:tabkin/storage/group_store.dart';
import 'package:tabkin/storage/identity_store.dart';
import 'package:tabkin/storage/settings_store.dart';

void main() {
  test('Lightning addresses are checked and lower-cased', () {
    expect(
      normalizeLightningAddress(' Bob@Wallet.Example.com '),
      'bob@wallet.example.com',
    );
    expect(normalizeLightningAddress('a.b+c_d-e@x-y.io'), 'a.b+c_d-e@x-y.io');
    for (final bad in [
      '',
      'bob',
      'bob@',
      '@wallet.com',
      'bob@wallet',
      'bob@@wallet.com',
      'bob smith@wallet.com',
      'lnurl1dp68gurn8ghj7',
      'bob@wallet.com/x',
    ]) {
      expect(normalizeLightningAddress(bad), isNull, reason: bad);
    }
  });

  test('pasted or scanned addresses are read like wallets write them', () {
    String? read(String t) => switch (parseAddressInput(t)) {
      AddressFound(:final address) => address,
      _ => null,
    };
    expect(read('bob@wallet.example'), 'bob@wallet.example');
    expect(read('  lightning:Bob@Wallet.Example \n'), 'bob@wallet.example');
    expect(read('LIGHTNING:bob@wallet.example'), 'bob@wallet.example');
    expect(read('lightning: bob@wallet.example'), 'bob@wallet.example');
    expect(
      parseAddressInput('LNURL1DP68GURN8GHJ7MRWVF5HGUEWW3EX2URWD93KK'),
      isA<AddressIsLnurl>(),
    );
    expect(
      parseAddressInput('lightning:lnurl1dp68gurn8ghj7'),
      isA<AddressIsLnurl>(),
    );
    expect(parseAddressInput('lnbc10u1p3xyz'), isA<AddressInvalid>());
    expect(parseAddressInput('https://example.com'), isA<AddressInvalid>());
    expect(parseAddressInput(''), isA<AddressInvalid>());
  });

  test('sats are rounded up from cents at the price', () {
    // 40.50 EUR at 100,000 EUR per BTC = 40,500 sats exactly.
    expect(satsFor(4050, 100000), 40500);
    // 1 cent at 90,000 per BTC = 11.11 sats, rounded up.
    expect(satsFor(1, 90000), 12);
    expect(satsFor(6275, 95432.1), 65754);
    expect(() => satsFor(0, 90000), throwsArgumentError);
    expect(() => satsFor(100, 0), throwsArgumentError);
  });

  group('preparing a payment', () {
    final asked = <Uri>[];
    late Map<String, Map<String, Object?>> answers;
    LightningPay pay() => LightningPay(
      getJson: (uri) async {
        asked.add(uri);
        final a =
            answers[uri.replace(query: '').toString().replaceAll('?', '')];
        if (a == null) throw const SocketException('offline');
        return a;
      },
    );

    setUp(() {
      asked.clear();
      answers = {
        'https://mempool.space/api/v1/prices': {'EUR': 100000, 'USD': 110000},
        'https://wallet.example/.well-known/lnurlp/bob': {
          'tag': 'payRequest',
          'callback': 'https://wallet.example/cb/bob',
          'minSendable': 1000,
          'maxSendable': 100000000000,
        },
        'https://wallet.example/cb/bob': {'pr': 'lnbc405000n1test'},
      };
    });

    test('gets an invoice for the amount in sats', () async {
      final p = await pay().prepare(
        address: 'bob@wallet.example',
        minor: 4050,
        currency: 'EUR',
      );
      expect(p.withAmount, isTrue);
      expect(p.sats, 40500);
      expect(p.uri.toString(), 'lightning:lnbc405000n1test');
      expect(asked.last.queryParameters['amount'], '40500000');
      // Only the price source and the recipient's domain were asked.
      expect(asked.map((u) => u.host).toSet(), {
        'mempool.space',
        'wallet.example',
      });
    });

    test('falls back to the bare address', () async {
      Future<void> bare(String currency, {int minor = 4050}) async {
        final p = await pay().prepare(
          address: 'bob@wallet.example',
          minor: minor,
          currency: currency,
        );
        expect(p.withAmount, isFalse);
        expect(p.uri.toString(), 'lightning:bob@wallet.example');
      }

      await bare('SEK'); // no price for it
      answers.remove('https://wallet.example/cb/bob');
      await bare('EUR'); // no invoice
      answers.remove('https://mempool.space/api/v1/prices');
      await bare('EUR'); // offline
    });

    test('respects the wallet limits', () async {
      answers['https://wallet.example/.well-known/lnurlp/bob']!['maxSendable'] =
          1000000;
      final p = await pay().prepare(
        address: 'bob@wallet.example',
        minor: 4050,
        currency: 'EUR',
      );
      expect(p.withAmount, isFalse);
    });
  });

  test('a Lightning address travels with the member', () async {
    final alice = await Identity.generate();
    final bob = await Identity.generate();
    final g = await GroupReplica.found(
      creator: alice,
      name: 'Lisbon',
      creatorName: 'Alice',
      lightningAddress: 'Alice@Wallet.Example',
    );
    expect(
      g.state.members[alice.publicKeyHex]!.lightningAddress,
      'alice@wallet.example',
    );
    await g.append(bob, EventType.memberJoined, {
      'name': 'Bob',
      'invitedBy': alice.publicKeyHex,
    }, minLamport: g.maxLamport + 1);
    expect(g.state.members[bob.publicKeyHex]!.lightningAddress, isNull);

    await g.append(bob, EventType.memberRenamed, {
      'name': 'Bob',
      'lightningAddress': 'bob@wallet.example',
    });
    final m = g.state.members[bob.publicKeyHex]!;
    expect(m.name, 'Bob');
    expect(m.lightningAddress, 'bob@wallet.example');
    expect(g.state.history.last.lightningAddress, 'bob@wallet.example');

    // Nonsense is not taken over; an empty one removes it.
    await g.append(bob, EventType.memberRenamed, {
      'name': 'Bob',
      'lightningAddress': 'not an address',
    });
    expect(g.state.members[bob.publicKeyHex]!.lightningAddress, isNull);
    await g.append(bob, EventType.memberRenamed, {
      'name': 'Bob',
      'lightningAddress': 'bob@wallet.example',
    });
    await g.append(bob, EventType.memberRenamed, {
      'name': 'Bob',
      'lightningAddress': '',
    });
    expect(g.state.members[bob.publicKeyHex]!.lightningAddress, isNull);
    expect(g.state.history.last.lightningAddress, '');
  });

  group('the app', () {
    late Directory dir;
    late AppController app;

    setUp(() async {
      FlutterSecureStorage.setMockInitialValues({});
      dir = await Directory.systemTemp.createTemp('tabkin-ln');
      app = AppController(
        identityStore: const IdentityStore(),
        groupStore: GroupStore(dir),
        settingsStore: SettingsStore(dir),
      )..me = await Identity.generate();
    });
    tearDown(() => dir.delete(recursive: true));

    test('shares the address with its groups and checks it', () async {
      final g = await app.createGroup('Lisbon', 'EUR');
      await expectLater(app.setLightningAddress('nope'), throwsFormatException);
      await app.setLightningAddress('Me@Wallet.Example');
      expect(app.lightningAddress, 'me@wallet.example');
      expect(
        g.state.members[app.me.publicKeyHex]!.lightningAddress,
        'me@wallet.example',
      );
      // Setting the same again writes nothing.
      final count = g.events.length;
      await app.setLightningAddress('me@wallet.example');
      expect(g.events.length, count);
      await app.setLightningAddress('');
      expect(g.state.members[app.me.publicKeyHex]!.lightningAddress, isNull);
      expect((await const IdentityStore().lightningAddress()), isNull);
    });

    test('records a settlement so the balances even out', () async {
      final bob = await Identity.generate();
      final g = await app.createGroup('Lisbon', 'EUR');
      final me = app.me.publicKeyHex;
      await g.append(bob, EventType.memberJoined, {
        'name': 'Bob',
        'invitedBy': me,
        'lightningAddress': 'bob@wallet.example',
      }, minLamport: g.maxLamport + 1);
      expect(
        g.state.members[bob.publicKeyHex]!.lightningAddress,
        'bob@wallet.example',
      );
      await app.addExpense(
        g,
        title: 'Dinner',
        amount: 8100,
        payer: bob.publicKeyHex,
        participants: [me, bob.publicKeyHex]..sort(),
        date: DateTime(2026, 12, 11),
      );
      final t = g.state.suggestedTransfers.single;
      expect(t, Transfer(me, bob.publicKeyHex, 4050));

      await app.recordSettlement(g, t);
      expect(g.state.suggestedTransfers, isEmpty);
      expect(g.state.balances.values.every((v) => v == 0), isTrue);
      final settled = g.state.expenses.first;
      expect(settled.settlement, isTrue);
      expect(settled.payer, me);
      expect(settled.participants, [bob.publicKeyHex]);
      // An edit keeps it a settlement.
      await app.editExpense(g, settled.id, {'amount': 4000});
      expect(g.state.expenses.first.settlement, isTrue);
    });
  });
}
