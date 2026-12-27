import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teili/core/group_replica.dart';
import 'package:teili/core/group_spending.dart';
import 'package:teili/core/group_stats.dart';
import 'package:teili/core/identity.dart';
import 'package:teili/state/app_controller.dart';
import 'package:teili/storage/group_store.dart';
import 'package:teili/storage/identity_store.dart';
import 'package:teili/storage/settings_store.dart';

void main() {
  late Directory dir;
  late AppController app;
  late GroupReplica g;
  late String me, lea;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('teili-spending');
    app = AppController(
      identityStore: const IdentityStore(),
      groupStore: GroupStore(dir),
      settingsStore: SettingsStore(dir),
      backgroundSync: false,
    )..me = await Identity.generate();
    me = app.me.publicKeyHex;
    await app.setDisplayName('Emma');
    g = await app.createGroup('Trip', 'EUR');
    lea = await app.addManagedMember(g, 'Lea');
  });
  tearDown(() => dir.delete(recursive: true));

  Future<void> bill(
    int amount,
    DateTime date, {
    String? payer,
    List<String>? with_,
    String? category,
    bool payment = false,
  }) async => app.addExpense(
    g,
    title: 'Bill',
    amount: amount,
    payer: payer ?? me,
    participants: with_ ?? ([me, lea]..sort()),
    date: date,
    settlement: payment,
    categoryId: category == null ? null : await app.categoryFor(g, category),
  );

  test('an empty group has nothing to count', () {
    final s = GroupSpending.of(g.state);
    expect(s.total, 0);
    expect(s.bills, 0);
    expect(s.topDay, isNull);
    expect(s.periods, isEmpty);
    expect(s.byCategory, isEmpty);
    expect(s.byPerson, isEmpty);
  });

  test('payments do not count and the total matches the header', () async {
    await bill(1001, DateTime(2026, 12, 1), category: 'Food');
    await bill(500, DateTime(2026, 12, 2), payer: lea, category: 'food ');
    await bill(250, DateTime(2026, 12, 3));
    await bill(
      400,
      DateTime(2026, 12, 3),
      payer: lea,
      with_: [me],
      payment: true,
    );
    final s = GroupSpending.of(g.state);
    expect(s.total, 1751);
    expect(s.total, GroupStats.of(g.state, me, DateTime(2026, 12, 3)).total);
    expect(s.bills, 3);
    // The payment on the 3rd does not make it the most expensive day.
    expect(s.topDay!.start, DateTime(2026, 12, 1));
    expect(s.topDay!.amount, 1001);
    // Food and food are one category, the bill without one is a row of its
    // own, and everything adds up to the total.
    expect(s.byCategory.map((c) => (c.category?.name, c.amount, c.bills)), [
      ('Food', 1501, 2),
      (null, 250, 1),
    ]);
    expect(s.byCategory.fold(0, (sum, c) => sum + c.amount), s.total);
    // The odd cent of 10.01 goes to one of the two, but none is lost.
    expect(s.byPerson.fold(0, (sum, p) => sum + p.share), s.total);
    expect(s.byPerson.fold(0, (sum, p) => sum + p.paid), s.total);
    final paid = {for (final p in s.byPerson) p.member: p.paid};
    expect(paid, {me: 1251, lea: 500});
  });

  test('edited and deleted bills count as they are now', () async {
    await bill(1000, DateTime(2026, 12, 1));
    await bill(3000, DateTime(2026, 12, 2));
    final [newer, older] = g.state.bills;
    await app.editExpense(g, older.id, {'amount': 2000});
    await app.deleteExpense(g, newer.id);
    final s = GroupSpending.of(g.state);
    expect(s.total, 2000);
    expect(s.bills, 1);
  });

  test('a removed category moves its bills to No category', () async {
    await bill(1000, DateTime(2026, 12, 1), category: 'Taxi');
    final id = g.state.categoryNamed('Taxi')!.id;
    await app.removeCategory(g, id);
    final s = GroupSpending.of(g.state);
    expect(s.byCategory.single.category, isNull);
    expect(s.byCategory.single.amount, 1000);
  });

  test('up to a month by day with the empty days, longer by month', () async {
    await bill(1000, DateTime(2026, 12, 1));
    await bill(500, DateTime(2026, 12, 4));
    var s = GroupSpending.of(g.state);
    expect(s.byMonth, isFalse);
    expect(s.periods.map((p) => (p.start.day, p.amount)), [
      (1, 1000),
      (2, 0),
      (3, 0),
      (4, 500),
    ]);
    await bill(700, DateTime(2027, 2, 10));
    s = GroupSpending.of(g.state);
    expect(s.byMonth, isTrue);
    expect(s.periods.map((p) => (p.start.year, p.start.month, p.amount)), [
      (2026, 12, 1500),
      (2027, 1, 0),
      (2027, 2, 700),
    ]);
  });

  test('a member without the app who paid shows with what they paid', () async {
    final other = await app.addManagedMember(g, 'Tom');
    await bill(
      900,
      DateTime(2026, 12, 1),
      payer: other,
      with_: [me, other]..sort(),
    );
    final s = GroupSpending.of(g.state);
    expect(s.byPerson.map((p) => p.member), containsAll([me, other]));
    expect(s.byPerson.firstWhere((p) => p.member == other).paid, 900);
  });

  test('the most expensive day takes the later one on a tie', () async {
    await bill(500, DateTime(2026, 12, 1));
    await bill(300, DateTime(2026, 12, 2));
    await bill(200, DateTime(2026, 12, 2));
    final s = GroupSpending.of(g.state);
    expect(s.topDay!.start, DateTime(2026, 12, 2));
    expect(s.topDay!.amount, 500);
  });

  test('the most expensive day follows edits and deletions', () async {
    await bill(500, DateTime(2026, 12, 1));
    await bill(900, DateTime(2026, 12, 5));
    var s = GroupSpending.of(g.state);
    expect(s.topDay!.start, DateTime(2026, 12, 5));
    final [dec5, dec1] = g.state.bills;
    await app.editExpense(g, dec1.id, {'amount': 1200});
    s = GroupSpending.of(g.state);
    expect(s.topDay!.start, DateTime(2026, 12, 1));
    await app.deleteExpense(g, dec1.id);
    s = GroupSpending.of(g.state);
    expect((s.topDay!.start, s.topDay!.amount), (DateTime(2026, 12, 5), 900));
    expect(dec5.amount, 900);
  });

  test(
    'the most expensive day stays a day when the chart shows months',
    () async {
      await bill(500, DateTime(2026, 10, 1));
      await bill(400, DateTime(2026, 12, 3));
      await bill(300, DateTime(2026, 12, 4));
      final s = GroupSpending.of(g.state);
      expect(s.byMonth, isTrue);
      expect((s.topDay!.start, s.topDay!.amount), (DateTime(2026, 10, 1), 500));
    },
  );

  group('average per day', () {
    test('one day divides by one', () async {
      await bill(1234, DateTime(2026, 12, 1));
      expect(GroupSpending.of(g.state).average, 1234);
    });

    test('days without spending count, payments do not', () async {
      await bill(1000, DateTime(2026, 12, 1));
      await bill(500, DateTime(2026, 12, 3));
      await bill(
        9000,
        DateTime(2026, 12, 9),
        payer: lea,
        with_: [me],
        payment: true,
      );
      // 15.00 over the 1st to the 3rd, the payment on the 9th left out.
      expect(GroupSpending.of(g.state).average, 500);
    });

    test('rounds to the cent', () async {
      await bill(1000, DateTime(2026, 12, 1));
      await bill(1, DateTime(2026, 12, 3));
      // 10.01 over three days is 3.3366…
      expect(GroupSpending.of(g.state).average, 334);
    });

    test('a change to summer time does not drop a day', () async {
      await bill(300, DateTime(2026, 3, 28, 12));
      await bill(300, DateTime(2026, 3, 30, 12));
      final s = GroupSpending.of(g.state);
      expect(s.periods, hasLength(3));
      expect(s.average, 200);
    });

    test('longer groups average per calendar month', () async {
      await bill(1000, DateTime(2026, 10, 31));
      await bill(2000, DateTime(2026, 12, 1));
      final s = GroupSpending.of(g.state);
      expect(s.byMonth, isTrue);
      // October, November and December.
      expect(s.average, 1000);
    });
  });

  group('unusual dates', () {
    // 27 Dec 2026, noon.
    final now = DateTime(2026, 12, 27, 12).millisecondsSinceEpoch;

    test(
      'a 1970 and a 2999 bill stay out of the chart, not the total',
      () async {
        await bill(1000, DateTime(2026, 12, 1));
        await bill(500, DateTime(2026, 12, 2));
        await bill(70000, DateTime(1970, 1, 1));
        await bill(99900, DateTime(2999, 6, 1));
        final s = GroupSpending.of(g.state, now: now);
        expect(s.unusualDates, 2);
        expect(s.bills, 4);
        expect(s.total, 171400);
        expect(s.byMonth, isFalse);
        expect(s.periods.map((p) => p.amount), [1000, 500]);
        expect(s.average, 750);
        expect(
          (s.topDay!.start, s.topDay!.amount),
          (DateTime(2026, 12, 1), 1000),
        );
        expect(s.byCategory.fold(0, (a, c) => a + c.amount), 171400);
        expect(s.byPerson.fold(0, (a, p) => a + p.share), 171400);
      },
    );

    test('exactly 10 years away still counts, a day more does not', () async {
      await bill(100, DateTime(2016, 12, 27));
      await bill(200, DateTime(2036, 12, 27, 23));
      await bill(400, DateTime(2016, 12, 26));
      await bill(800, DateTime(2036, 12, 28));
      final s = GroupSpending.of(g.state, now: now);
      expect(s.unusualDates, 2);
      expect(s.periods.first.start, DateTime(2016, 12));
      expect(s.periods.last.start, DateTime(2036, 12));
      expect(s.periods.fold(0, (a, p) => a + p.amount), 300);
    });

    test('a date past what DateTime holds does not throw', () async {
      await bill(100, DateTime(2026, 12, 1));
      await bill(200, DateTime(2026, 12, 2));
      final [last, _] = g.state.bills;
      await app.editExpense(g, last.id, {'date': 9000000000000000});
      final s = GroupSpending.of(g.state, now: now);
      expect(s.unusualDates, 1);
      expect(s.periods.map((p) => p.amount), [100]);
    });

    test('only unusual dates leave no chart, average or top day', () async {
      await bill(500, DateTime(1970, 1, 1));
      final s = GroupSpending.of(g.state, now: now);
      expect(s.unusualDates, 1);
      expect(s.bills, 1);
      expect(s.total, 500);
      expect(s.periods, isEmpty);
      expect(s.average, 0);
      expect(s.topDay, isNull);
    });
  });
}
