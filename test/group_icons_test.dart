import 'package:flutter_test/flutter_test.dart';
import 'package:teili/core/group_icons.dart';
import 'package:teili/core/group_style.dart';
import 'package:teili/ui/group_icon_data.dart';

void main() {
  group('the table', () {
    test('has between 300 and 500 icons, each once', () {
      final ids = [for (final i in groupIcons) i.id];
      expect(ids.length, inInclusiveRange(300, 500));
      expect(ids.toSet().length, ids.length);
    });

    test('every icon has words in both languages and a glyph', () {
      for (final i in groupIcons) {
        expect(i.en, isNotEmpty, reason: i.id);
        expect(i.de, isNotEmpty, reason: i.id);
        for (final w in [...i.en, ...i.de]) {
          expect(w.trim(), w, reason: i.id);
          expect(w, isNotEmpty, reason: i.id);
        }
        expect(groupIconData[i.id], isNotNull, reason: i.id);
      }
      expect(groupIconData.keys.toSet(), {for (final i in groupIcons) i.id});
    });

    test('every section has icons and the neutral icon is there', () {
      for (final s in IconSection.values) {
        expect(groupIcons.where((i) => i.section == s), isNotEmpty);
      }
      expect(groupIconNamed(neutralGroupIcon), isNotNull);
      expect(groupIconNamed('no-such-icon'), isNull);
    });

    test('the kinds of 0.6.0 keep their icons', () {
      for (final kind in GroupType.values) {
        final id = kindIcon(kind);
        if (id != null) expect(groupIconNamed(id), isNotNull, reason: id);
      }
    });

    test('names start with a capital in either language', () {
      final flight = groupIconNamed('flight')!;
      expect(flight.label('en'), 'Plane');
      expect(flight.label('de'), 'Flugzeug');
      expect(flight.label('fr'), 'Plane');
    });
  });

  group('folding', () {
    test('case, umlauts and their spelt out forms are the same', () {
      expect(foldForIcons('GEPÄCK'), 'gepaeck');
      expect(foldForIcons('Gepaeck'), 'gepaeck');
      expect(foldForIcons('Straße'), 'strasse');
      expect(foldForIcons('Café  Crème!'), 'cafe creme');
      expect(foldForIcons('  WG-Kasse 2027 '), 'wg kasse 2027');
    });
  });

  group('automatic icon', () {
    test('fits typical names in English and German', () {
      for (final (name, icon) in [
        ('Urlaub Italien', 'luggage'),
        ('WG Kasse', 'home'),
        ('Skiing 2027', 'downhill_skiing'),
        ('Geburtstag Anna', 'cake'),
        ('Spieleabend', 'casino'),
        ('Spieleabende', 'casino'),
        ('Lisbon trip', 'luggage'),
        ('Pizza night', 'local_pizza'),
        ('Pizzas', 'local_pizza'),
        ('Kartenspiel', 'casino'),
        ('Fußballturnier', 'sports_score'),
        ('Fussball', 'sports_soccer'),
        ('Family', 'family_restroom'),
        ('Familie Müller', 'family_restroom'),
        ('Ice cream', 'icecream'),
        ('Hochzeit', 'favorite'),
        ('Hochzeitsreise', 'luggage'),
      ]) {
        expect(automaticIcon(name), icon, reason: name);
      }
    });

    test('takes no word from inside another', () {
      expect(automaticIcon('Autor'), neutralGroupIcon);
      expect(automaticIcon('Autorenlesung'), neutralGroupIcon);
      expect(automaticIcon('Auto'), 'directions_car');
      expect(automaticIcon('Autos'), 'directions_car');
    });

    test('takes the first word that fits', () {
      expect(automaticIcon('Pizza und Bier'), 'local_pizza');
      expect(automaticIcon('Bier und Pizza'), 'sports_bar');
    });

    test('is neutral for a name that says nothing', () {
      for (final name in ['', '2027', 'Anna & Ben', 'Xyzzy']) {
        expect(automaticIcon(name), neutralGroupIcon, reason: name);
      }
    });

    test('is the same whatever the app language', () {
      // Nothing here depends on a locale, so every phone gets the same.
      expect(automaticIcon('Wandern'), automaticIcon('wandern'));
      expect(automaticIcon('Wandern'), 'hiking');
      expect(automaticIcon('Hiking'), 'hiking');
    });
  });

  group('search', () {
    List<String> ids(String q) => [for (final i in searchIcons(q)) i.id];

    test('finds icons in both languages, also by part of a word', () {
      expect(ids('hund').first, 'pets');
      expect(ids('dog').first, 'pets');
      expect(ids('Gepäck'), contains('luggage'));
      expect(ids('gepaeck'), contains('luggage'));
      expect(ids('FAHRR'), contains('directions_bike'));
      expect(ids('bike'), contains('directions_bike'));
      expect(ids('kaffee').first, 'local_cafe');
    });

    test('puts an exact word before one that only starts with it', () {
      final found = ids('ski');
      expect(found.first, 'downhill_skiing');
    });

    test('needs every word of the search', () {
      expect(ids('ice cream'), contains('icecream'));
      expect(ids('ice xyzzy'), isEmpty);
    });

    test('shows everything for an empty search and nothing for nonsense', () {
      expect(searchIcons('  '), hasLength(groupIcons.length));
      expect(searchIcons('xyzzy'), isEmpty);
    });

    test('stays quick while typing', () {
      final watch = Stopwatch()..start();
      for (final q in ['k', 'ka', 'kaf', 'kaff', 'kaffe', 'kaffee']) {
        for (var i = 0; i < 20; i++) {
          searchIcons(q);
        }
      }
      // 120 searches, so one well under a frame.
      expect(watch.elapsedMilliseconds, lessThan(1200));
    });
  });
}
