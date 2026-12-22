import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teili/core/events.dart';
import 'package:teili/core/group_replica.dart';
import 'package:teili/core/identity.dart';
import 'package:teili/core/lightning.dart';
import 'package:teili/core/split.dart';
import 'package:teili/state/app_controller.dart';
import 'package:teili/storage/group_store.dart';
import 'package:teili/storage/identity_store.dart';
import 'package:teili/storage/settings_store.dart';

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

  // From LUD-01.
  const ludExample =
      'LNURL1DP68GURN8GHJ7UM9WFMXJCM99E3K7MF0V9CXJ0M385EKVCENXC6R2C35XVUKXEFCV5'
      'MKVV34X5EKZD3EV56NYD3HXQURZEPEXEJXXEPNXSCRVWFNV9NXZCN9XQ6XYEFHVGCXXCMY'
      'XYMNSERXFQ5FNS';
  const ludUrl =
      'https://service.com/api?q=3fc3645b439ce8e7f2553a69e5267081d96dcd340693'
      'afabe04be7b0ccd178df';

  test('pasted or scanned targets are read like wallets write them', () {
    final n = normalizePayTarget;
    expect(n('bob@wallet.example'), 'bob@wallet.example');
    expect(n('  lightning:Bob@Wallet.Example \n'), 'bob@wallet.example');
    expect(n('LIGHTNING:bob@wallet.example'), 'bob@wallet.example');
    expect(n('lightning: bob@wallet.example'), 'bob@wallet.example');
    expect(n(ludExample), ludExample.toLowerCase());
    expect(
      n('lightning:${ludExample.toLowerCase()}'),
      ludExample.toLowerCase(),
    );
    expect(n('lnbc10u1p3xyz'), isNull);
    expect(n('https://example.com'), isNull);
    expect(n('lnurl1dp68gurn8ghj7'), isNull); // cut short
    expect(n(''), isNull);
  });

  test('LNURLs decode to their URL, https only', () {
    expect(decodeLnurl(ludExample).toString(), ludUrl);
    expect(decodeLnurl(ludExample.toLowerCase()).toString(), ludUrl);
    // Mixed case is not bech32.
    expect(decodeLnurl('L${ludExample.substring(1).toLowerCase()}'), isNull);
    // One wrong character breaks the checksum.
    expect(
      decodeLnurl('${ludExample.substring(0, 30)}Q${ludExample.substring(31)}'),
      isNull,
    );
    for (final url in [
      'https://wallet.example/lnurlp/bob',
      'http://abcdef.onion/lnurlp/bob',
    ]) {
      expect(decodeLnurl(encodeLnurl(Uri.parse(url))).toString(), url);
    }
    expect(
      decodeLnurl(encodeLnurl(Uri.parse('http://wallet.example/p'))),
      isNull,
    );
  });

  test('lnurlp:// becomes an LNURL for the same https URL', () {
    final t = normalizePayTarget('lnurlp://wallet.example/lnurlp/bob')!;
    expect(isLnurl(t), isTrue);
    expect(payTargetUrl(t).toString(), 'https://wallet.example/lnurlp/bob');
    final onion = normalizePayTarget('LNURLP://abcdef.onion/p')!;
    expect(payTargetUrl(onion).toString(), 'http://abcdef.onion/p');
    expect(normalizePayTarget('lnurlp://'), isNull);
  });

  test('targets are shown short', () {
    expect(shortPayTarget('bob@wallet.example'), 'bob@wallet.example');
    final t = normalizePayTarget(ludExample)!;
    expect(
      shortPayTarget(t),
      'LNURL …${ludExample.substring(ludExample.length - 8)}',
    );
  });

  test('a comment fits what the server allows', () {
    expect(fitComment('Family', null), isNull);
    expect(fitComment('Family', 0), isNull);
    expect(fitComment('Family', 'ten'), isNull);
    expect(fitComment('   ', 10), isNull);
    expect(fitComment('Family', 3), 'Fam');
    expect(fitComment('Größenwahn', 10), 'Größenwa');
    expect(fitComment('Größe', 3), 'Gr');
    expect(fitComment('Family', 300), 'Family');
    expect(groupComment('', 20), 'Teili');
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
        target: 'bob@wallet.example',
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
          target: 'bob@wallet.example',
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

    final bobLnurl = encodeLnurl(Uri.parse('https://wallet.example/lnurlp/x7'))
        .toLowerCase();

    group('the group name as comment', () {
      Future<String?> commentSent(Object? allowed, String groupName) async {
        final bob = answers['https://wallet.example/.well-known/lnurlp/bob']!;
        if (allowed == null) {
          bob.remove('commentAllowed');
        } else {
          bob['commentAllowed'] = allowed;
        }
        asked.clear();
        final p = await pay().prepare(
          target: 'bob@wallet.example',
          minor: 4050,
          currency: 'EUR',
          groupName: groupName,
        );
        expect(p.withAmount, isTrue);
        final cb = asked.last;
        expect(cb.queryParameters['amount'], '40500000');
        return cb.queryParameters['comment'];
      }

      test('none when the server takes none', () async {
        expect(await commentSent(null, 'Family'), isNull);
        expect(await commentSent(0, 'Family'), isNull);
      });

      test('with Teili in front when it fits', () async {
        expect(await commentSent(255, 'Family'), 'Teili · Family');
        // 15 bytes, as the dot takes two.
        expect(await commentSent(15, 'Family'), 'Teili · Family');
        expect(await commentSent(14, 'Family'), 'Family');
      });

      test('the name alone when space is short, cut at the end', () async {
        expect(await commentSent(10, 'Family'), 'Family');
        expect(await commentSent(5, 'Family trip'), 'Famil');
        expect(await commentSent(8, 'Ski trip 2027'), 'Ski trip');
      });

      test('a server that refuses the comment is asked again without', () async {
        final callbacks = <Uri>[];
        final refusing = LightningPay(
          getJson: (uri) async {
            if (uri.path == '/cb/bob') {
              callbacks.add(uri);
              if (uri.queryParameters.containsKey('comment')) {
                return {'status': 'ERROR', 'reason': 'Comment too long'};
              }
            }
            final a =
                answers[uri.replace(query: '').toString().replaceAll('?', '')];
            if (a == null) throw const SocketException('offline');
            return a;
          },
        );
        answers['https://wallet.example/.well-known/lnurlp/bob']!['commentAllowed'] =
            50;
        final p = await refusing.prepare(
          target: 'bob@wallet.example',
          minor: 4050,
          currency: 'EUR',
          groupName: 'Family',
        );
        expect(p.withAmount, isTrue);
        expect(p.uri.toString(), 'lightning:lnbc405000n1test');
        expect(callbacks, hasLength(2));
        expect(callbacks.first.queryParameters['comment'], 'Teili · Family');
        expect(callbacks.last.queryParameters.containsKey('comment'), isFalse);
      });

      test('an error status is asked again too, an offline server is not', () async {
        var calls = 0;
        LightningPay failing(Object error) => LightningPay(
          getJson: (uri) async {
            if (uri.path == '/cb/bob') {
              calls++;
              if (uri.queryParameters.containsKey('comment')) throw error;
            }
            final a =
                answers[uri.replace(query: '').toString().replaceAll('?', '')];
            if (a == null) throw const SocketException('offline');
            return a;
          },
        );
        answers['https://wallet.example/.well-known/lnurlp/bob']!['commentAllowed'] =
            50;
        Future<LightningPayment> go(Object error) => failing(error).prepare(
          target: 'bob@wallet.example',
          minor: 4050,
          currency: 'EUR',
          groupName: 'Family',
        );
        expect((await go(const HttpException('400'))).withAmount, isTrue);
        expect(calls, 2);
        calls = 0;
        expect(
          (await go(const SocketException('offline'))).withAmount,
          isFalse,
        );
        expect(calls, 1);
      });

      test('umlauts and emoji are sent whole and encoded', () async {
        expect(
          await commentSent(100, 'Größe 🏔️ Tour'),
          'Teili · Größe 🏔️ Tour',
        );
        // Ü takes two bytes, so 5 holds only 4 letters.
        expect(await commentSent(5, 'Übung'), 'Übun');
        // The mountain is four bytes, so it is not cut in half.
        expect(await commentSent(3, '🏔 Hütte'), isNull);
        expect(await commentSent(4, '🏔 Hütte'), '🏔');

        expect(asked.last.toString(), contains('comment=%F0%9F%8F%94'));
      });
    });

    test('pays an LNURL at its own URL', () async {
      answers['https://wallet.example/lnurlp/x7'] =
          answers['https://wallet.example/.well-known/lnurlp/bob']!;
      final p = await pay().prepare(
        target: bobLnurl,
        minor: 4050,
        currency: 'EUR',
      );
      expect(p.withAmount, isTrue);
      expect(p.uri.toString(), 'lightning:lnbc405000n1test');
      expect(
        asked.map((u) => u.path),
        isNot(contains(startsWith('/.well-known'))),
      );
      answers.remove('https://wallet.example/cb/bob');
      final bare = await pay().prepare(
        target: bobLnurl,
        minor: 4050,
        currency: 'EUR',
      );
      expect(bare.withAmount, isFalse);
      expect(bare.uri.toString(), 'lightning:${bobLnurl.toUpperCase()}');
    });

    test('an LNURL is checked once before it is saved', () async {
      expect(
        ((await pay().check('bob@wallet.example')) as TargetOk).target,
        'bob@wallet.example',
      );
      expect(asked, isEmpty); // addresses are not asked

      answers['https://wallet.example/lnurlp/x7'] = {
        'tag': 'withdrawRequest',
        'callback': 'https://wallet.example/w',
      };
      expect(await pay().check(bobLnurl), isA<TargetNotPay>());
      answers['https://wallet.example/lnurlp/x7'] = {'tag': 'login'};
      expect(await pay().check(bobLnurl), isA<TargetNotPay>());
      answers.remove('https://wallet.example/lnurlp/x7');
      expect(await pay().check(bobLnurl), isA<TargetUnreachable>());

      answers['https://wallet.example/lnurlp/x7'] = {
        'tag': 'payRequest',
        'callback': 'https://wallet.example/cb/other',
        'metadata': '[["text/plain","Pay Bob"]]',
      };
      expect(((await pay().check(bobLnurl)) as TargetOk).target, bobLnurl);

      // The wallet names its address, and it leads to the same place.
      answers['https://wallet.example/lnurlp/x7'] = {
        'tag': 'payRequest',
        'callback': 'https://wallet.example/cb/bob',
        'metadata': '[["text/plain","Pay Bob"],["text/identifier","Bob@Wallet.Example"]]',
      };
      expect(
        ((await pay().check(bobLnurl)) as TargetOk).target,
        'bob@wallet.example',
      );
      // A named address that leads elsewhere is not trusted.
      answers['https://wallet.example/.well-known/lnurlp/bob']!['callback'] =
          'https://wallet.example/cb/someone-else';
      expect(((await pay().check(bobLnurl)) as TargetOk).target, bobLnurl);
    });

    test('respects the wallet limits', () async {
      answers['https://wallet.example/.well-known/lnurlp/bob']!['maxSendable'] =
          1000000;
      final p = await pay().prepare(
        target: 'bob@wallet.example',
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

    // An LNURL-pay travels the same way, in lower case.
    await g.append(bob, EventType.memberRenamed, {
      'name': 'Bob',
      'lightningAddress': ludExample,
    });
    expect(
      g.state.members[bob.publicKeyHex]!.lightningAddress,
      ludExample.toLowerCase(),
    );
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
      dir = await Directory.systemTemp.createTemp('teili-ln');
      app = AppController(
        identityStore: const IdentityStore(),
        groupStore: GroupStore(dir),
        settingsStore: SettingsStore(dir),
        backgroundSync: false,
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
