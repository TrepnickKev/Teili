import 'package:flutter_test/flutter_test.dart';
import 'package:teili/core/events.dart';
import 'package:teili/core/group_replica.dart';
import 'package:teili/core/group_state.dart';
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

  Future<void> remove(GroupReplica g, Identity by, String id) => g.append(
    by,
    EventType.categoryRemoved,
    {'categoryId': id, 'categoryIds': g.state.categoryIdsLike(id)},
  );

  group('remove', () {
    test('keeps the bills, without a category', () async {
      await category(a, alice, 'food', 'Food');
      await bill(a, alice, 'pizza', 'Pizza', 3000, cat: 'food');
      await remove(a, alice, 'food');
      final s = a.state;
      expect(s.categories, isEmpty);
      expect(s.expense('pizza')!.amount, 3000);
      expect(s.categoryOf(s.expense('pizza')!), isNull);
      expect(
        s.history
            .where((h) => h.type == EventType.categoryRemoved)
            .single
            .categoryName,
        'Food',
      );
      // The name is free for a new category, which starts empty.
      await category(a, alice, 'food2', 'Food');
      expect(a.state.categoryUses('food2'), 0);
      expect(a.state.categoryNamed('food')!.id, 'food2');
    });

    test('takes every category of the same name with it', () async {
      await category(a, alice, 'food', 'Food');
      await category(b, bob, 'food-b', 'food ');
      await syncInMemory(a, b);
      await remove(a, alice, 'food-b');
      expect(a.state.categories, isEmpty);
    });

    test('a bill added concurrently with it has none either', () async {
      await category(a, alice, 'food', 'Food');
      await syncInMemory(a, b);
      await remove(a, alice, 'food');
      await bill(b, bob, 'soup', 'Soup', 1000, cat: 'food');
      await syncInMemory(a, b);
      for (final g in [a, b]) {
        expect(g.state.categoryOf(g.state.expense('soup')!), isNull);
        expect(g.state.categories, isEmpty);
      }
    });

    test('a concurrent rename or merge does not bring it back', () async {
      await category(a, alice, 'food', 'Food');
      await category(a, alice, 'fun', 'Fun');
      await bill(a, alice, 'pizza', 'Pizza', 3000, cat: 'food');
      await syncInMemory(a, b);
      await remove(a, alice, 'food');
      await rename(b, bob, 'food', 'Fun');
      await syncInMemory(a, b);
      for (final g in [a, b]) {
        expect(g.state.categories.map((c) => c.name), ['Fun']);
        expect(g.state.categoryOf(g.state.expense('pizza')!), isNull);
      }
    });

    test('a merge into a category removed meanwhile ends the same', () async {
      await category(a, alice, 'food', 'Food');
      await category(a, alice, 'meals', 'Meals');
      await bill(a, alice, 'soup', 'Soup', 1000, cat: 'meals');
      await syncInMemory(a, b);
      await remove(a, alice, 'food');
      await rename(b, bob, 'meals', 'Food');
      await syncInMemory(a, b);
      // Whatever the order, every phone shows the same.
      expect(
        a.state.categories.map((c) => c.name),
        b.state.categories.map((c) => c.name),
      );
      expect(
        a.state.categoryOf(a.state.expense('soup')!)?.name,
        b.state.categoryOf(b.state.expense('soup')!)?.name,
      );
    });

    test('a merge into it at the same time keeps the merged bills', () async {
      // Alice removes the empty Food while Bob merges Meals into it. In
      // either order only Food goes, and Soup stays in its category.
      await category(a, alice, 'food', 'Food');
      await category(a, alice, 'meals', 'Meals');
      await bill(a, alice, 'soup', 'Soup', 1000, cat: 'meals');
      await syncInMemory(a, b);
      // Two more entries first, so Alice's removal comes after Bob's merge
      // in every phone's order, the case that went wrong.
      await category(a, alice, 'x1', 'X1');
      await category(a, alice, 'x2', 'X2');
      await remove(a, alice, 'food');
      await rename(b, bob, 'meals', 'Food');
      await syncInMemory(a, b);
      for (final g in [a, b]) {
        final s = g.state;
        expect(s.categoryOf(s.expense('soup')!)?.name, 'Food');
        expect(s.categories.map((c) => c.name), ['Food', 'X1', 'X2']);
      }
    });

    test('a rename at the same time removes only that category', () async {
      await category(a, alice, 'food', 'Food');
      await category(a, alice, 'groc', 'Groceries');
      await bill(a, alice, 'milk', 'Milk', 200, cat: 'groc');
      await syncInMemory(a, b);
      // Bob's rename merges Food into Groceries, Alice removes Food after
      // two more entries, so the removal comes after the rename.
      await rename(b, bob, 'food', 'Groceries');
      await category(a, alice, 'x1', 'X1');
      await category(a, alice, 'x2', 'X2');
      await remove(a, alice, 'food');
      await syncInMemory(a, b);
      for (final g in [a, b]) {
        final s = g.state;
        expect(s.categories.map((c) => c.name), ['Groceries', 'X1', 'X2']);
        expect(s.categoryOf(s.expense('milk')!)!.name, 'Groceries');
      }
    });

    test('a second removal or an unknown category changes nothing', () async {
      await category(a, alice, 'food', 'Food');
      await syncInMemory(a, b);
      await remove(a, alice, 'food');
      await remove(b, bob, 'food');
      await remove(a, alice, 'nope');
      await syncInMemory(a, b);
      expect(
        a.state.history.where((h) => h.type == EventType.categoryRemoved),
        hasLength(1),
      );
    });

    test('an older version ignores it and keeps the category', () async {
      await category(a, alice, 'food', 'Food');
      await bill(a, alice, 'pizza', 'Pizza', 3000, cat: 'food');
      await remove(a, alice, 'food');
      // An older version knows no categoryRemoved and drops it on reading.
      final removal = a.events.firstWhere(
        (e) => e.type == EventType.categoryRemoved,
      );
      final json = removal.toJson()..['type'] = 'somethingNewer';
      expect(GroupEvent.tryFromJson(json), isNull);
      final old = GroupState.fold(
        a.groupId,
        a.events.where((e) => e.type != EventType.categoryRemoved),
      );
      expect(old.categoryOf(old.expense('pizza')!)!.name, 'Food');
    });
  });

  test(
    'a category added on the Categories screen is offered until used',
    () async {
      await a.append(alice, EventType.categoryCreated, {
        'categoryId': 'fun',
        'name': 'Fun',
        'listed': true,
      });
      await category(a, alice, 'misc', 'Misc');
      expect(a.state.categoriesOffered.map((c) => c.name), ['Fun']);
      expect(a.state.categoriesInUse, isEmpty);
      await bill(a, alice, 'kino', 'Cinema', 2000, cat: 'fun');
      expect(a.state.categoriesOffered.map((c) => c.name), ['Fun']);
      // Once its bills are gone it is hidden like any other.
      await a.append(alice, EventType.expenseDeleted, {'expenseId': 'kino'});
      expect(a.state.categoriesOffered, isEmpty);
    },
  );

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
