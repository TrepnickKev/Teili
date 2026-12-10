import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tabkin/core/events.dart';
import 'package:tabkin/core/group_replica.dart';
import 'package:tabkin/core/identity.dart';
import 'package:tabkin/storage/group_store.dart';

void main() {
  late Directory dir;
  setUp(() async => dir = await Directory.systemTemp.createTemp('tabkin-gs'));
  tearDown(() => dir.delete(recursive: true));

  test('saves that overlap keep the group intact', () async {
    final alice = await Identity.generate();
    final g = await GroupReplica.found(
      creator: alice,
      name: 'Trip',
      creatorName: 'Alice',
    );
    final store = GroupStore(dir);
    final saves = <Future<void>>[];
    for (var i = 0; i < 20; i++) {
      await g.append(alice, EventType.groupRenamed, {'name': 'Trip $i'});
      saves.add(store.save(g));
    }
    await Future.wait(saves);
    final loaded = await store.loadAll();
    expect(loaded, hasLength(1));
    expect(loaded.single.state.name, 'Trip 19');
  });

  test('a delete after a save leaves no file behind', () async {
    final alice = await Identity.generate();
    final g = await GroupReplica.found(
      creator: alice,
      name: 'Trip',
      creatorName: 'Alice',
    );
    final store = GroupStore(dir);
    final save = store.save(g);
    final delete = store.delete(g.groupId);
    await Future.wait([save, delete]);
    expect(await store.loadAll(), isEmpty);
  });
}
