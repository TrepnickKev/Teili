import 'package:flutter_test/flutter_test.dart';
import 'package:teili/core/events.dart';
import 'package:teili/core/group_replica.dart';
import 'package:teili/core/identity.dart';
import 'package:teili/l10n/app_localizations_en.dart';
import 'package:teili/ui/bill_search.dart';

import 'replica_test.dart' show inviteFrom, joinFromInvite, syncInMemory;

void main() {
  late Identity alice, bob;
  late GroupReplica a, b;
  final l = AppLocalizationsEn();

  setUpAll(() async {
    alice = await Identity.generate();
    bob = await Identity.generate();
  });

  setUp(() async {
    a = await GroupReplica.found(
      creator: alice,
      name: 'Trip',
      creatorName: 'Alice',
    );
    b = await joinFromInvite(bob, 'Bob', inviteFrom(a, alice));
    await syncInMemory(a, b);
  });

  Future<void> category(GroupReplica g, Identity by, String id, String name) =>
      g.append(by, EventType.categoryCreated, {'categoryId': id, 'name': name});

  Future<void> rename(GroupReplica g, Identity by, String id, String name) =>
      g.append(by, EventType.categoryRenamed, {'categoryId': id, 'name': name});

  Future<void> bill(
    GroupReplica g,
    Identity by,
    String id,
    String title,
    int amount, {
    String? cat,
    bool settlement = false,
  }) => g.append(by, EventType.expenseAdded, {
    'expenseId': id,
    'title': title,
    'amount': amount,
    'payer': by.publicKeyHex,
    'participants': settlement
        ? [alice.publicKeyHex]
        : [alice.publicKeyHex, bob.publicKeyHex],
    'date': 0,
    'category': ?cat,
    if (settlement) 'settlement': true,
  });

  test('a bill gets a category that every member sees', () async {
    await category(a, alice, 'food', 'Food');
    await bill(a, alice, 'pizza', 'Pizza', 3000, cat: 'food');
    await syncInMemory(a, b);
    for (final s in [a.state, b.state]) {
      expect(s.categories.map((c) => c.name), ['Food']);
      expect(s.categoryOf(s.expense('pizza')!)?.name, 'Food');
      expect(s.categoryUses('food'), 1);
    }
  });

  test('payments and blank names get no category', () async {
    await a.append(alice, EventType.categoryCreated, {
      'categoryId': 'x',
      'name': '   ',
    });
    await category(a, bob, 'y', 'Food');
    await bill(a, bob, 'pay', '', 1000, cat: 'y', settlement: true);
    final s = a.state;
    expect(s.categories.map((c) => c.name), ['Food']);
    expect(s.expense('pay')!.categoryId, isNull);
  });

  test('the same name added on two phones is one category', () async {
    await category(a, alice, 'a-food', 'Food');
    await category(b, bob, 'b-food', ' food  ');
    await bill(a, alice, 'pizza', 'Pizza', 3000, cat: 'a-food');
    await bill(b, bob, 'pasta', 'Pasta', 2000, cat: 'b-food');
    await syncInMemory(a, b);
    for (final s in [a.state, b.state]) {
      expect(s.categories, hasLength(1));
      final one = s.categories.single;
      expect(s.categoryOf(s.expense('pizza')!)!.id, one.id);
      expect(s.categoryOf(s.expense('pasta')!)!.id, one.id);
      expect(s.categoryUses(one.id), 2);
    }
    expect(a.state.categories.single.id, b.state.categories.single.id);
  });

  test('a rename reaches every bill and both same-named categories', () async {
    await category(a, alice, 'a-food', 'Food');
    await category(b, bob, 'b-food', 'food');
    await bill(a, alice, 'pizza', 'Pizza', 3000, cat: 'a-food');
    await bill(b, bob, 'pasta', 'Pasta', 2000, cat: 'b-food');
    await syncInMemory(a, b);
    await rename(b, bob, 'b-food', 'Groceries');
    await syncInMemory(a, b);
    for (final s in [a.state, b.state]) {
      expect(s.categories.map((c) => c.name), ['Groceries']);
      expect(s.categoryOf(s.expense('pizza')!)!.name, 'Groceries');
      expect(s.categoryOf(s.expense('pasta')!)!.name, 'Groceries');
    }
  });

  test('renaming to an existing name merges the categories', () async {
    await category(a, alice, 'food', 'Food');
    await category(a, alice, 'meals', 'Meals');
    await bill(a, alice, 'pizza', 'Pizza', 3000, cat: 'food');
    await bill(a, alice, 'soup', 'Soup', 1000, cat: 'meals');
    await rename(a, alice, 'meals', 'Food');
    final s = a.state;
    expect(s.categories.map((c) => c.name), ['Food']);
    expect(s.categoryUses('food'), 2);
    // Renaming the merged one renames all of it.
    await rename(a, alice, 'food', 'Eating out');
    expect(a.state.categories.map((c) => c.name), ['Eating out']);
    expect(a.state.categoryUses('meals'), 2);
  });

  test('concurrent renames end the same on every phone', () async {
    await category(a, alice, 'food', 'Food');
    await syncInMemory(a, b);
    await rename(a, alice, 'food', 'Groceries');
    await rename(b, bob, 'food', 'Meals');
    await syncInMemory(a, b);
    expect(a.state.categories.single.name, b.state.categories.single.name);
    expect(
      a.state.history.where((h) => h.type == EventType.categoryRenamed),
      hasLength(2),
    );
  });

  test('only categories with bills are in use', () async {
    await category(a, alice, 'food', 'Food');
    await category(a, alice, 'fun', 'Fun');
    await bill(a, alice, 'pizza', 'Pizza', 3000, cat: 'food');
    await bill(a, alice, 'kino', 'Cinema', 2000, cat: 'fun');
    await a.append(alice, EventType.expenseDeleted, {'expenseId': 'kino'});
    final s = a.state;
    expect(s.categoriesInUse.map((c) => c.name), ['Food']);
    expect(s.categories.map((c) => c.name), ['Food', 'Fun']);
    expect(s.categoryUsage, {'food': 1});
  });

  test('an edit can change or clear the category', () async {
    await category(a, alice, 'food', 'Food');
    await category(a, alice, 'fun', 'Fun');
    await bill(a, alice, 'pizza', 'Pizza', 3000, cat: 'food');
    await a.append(alice, EventType.expenseEdited, {
      'expenseId': 'pizza',
      'amount': 3500,
    });
    expect(a.state.categoryOf(a.state.expense('pizza')!)!.name, 'Food');
    await a.append(alice, EventType.expenseEdited, {
      'expenseId': 'pizza',
      'category': 'fun',
    });
    expect(a.state.categoryOf(a.state.expense('pizza')!)!.name, 'Fun');
    await a.append(alice, EventType.expenseEdited, {
      'expenseId': 'pizza',
      'category': null,
    });
    expect(a.state.expense('pizza')!.categoryId, isNull);
  });

  group('search', () {
    setUp(() async {
      await category(a, alice, 'food', 'Food');
      await category(a, alice, 'fun', 'Fun');
      await bill(a, alice, 'pizza', 'Pizza Napoli', 3050, cat: 'food');
      await bill(a, bob, 'kino', 'Cinema', 2400, cat: 'fun');
      await bill(a, bob, 'pay', '', 1000, settlement: true);
    });

    List<String> find(String q, {String? cat}) => [
      for (final e in a.state.expenses)
        if (billMatches(e, a.state, l, q, categoryId: cat)) e.id,
    ]..sort();

    test('matches description, category, names and amounts', () {
      expect(find(''), ['kino', 'pay', 'pizza']);
      expect(find('napoli'), ['pizza']);
      expect(find('FOOD'), ['pizza']);
      expect(find('bob'), ['kino', 'pay', 'pizza']);
      expect(find('30.50'), ['pizza']);
      expect(find('30,5'), ['pizza']);
      expect(find('cinema bob'), ['kino']);
      expect(find('nothing'), isEmpty);
    });

    test('amounts match with thousands separators in both styles', () async {
      await bill(a, alice, 'tv', 'TV', 123456, cat: 'fun');
      expect(find('1.234,56'), ['tv']);
      expect(find('1,234.56'), ['tv']);
      expect(find('1234'), ['tv']);
      expect(find('1.234'), ['tv']);
      expect(find('24,6'), isEmpty);
    });

    test('a payment is found by its names', () {
      expect(find('bob paid'), ['pay']);
    });

    test('the category filter combines with the text', () {
      expect(find('', cat: 'fun'), ['kino']);
      expect(find('pizza', cat: 'fun'), isEmpty);
      expect(find('bob', cat: 'food'), ['pizza']);
    });
  });
}
