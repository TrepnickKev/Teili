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

    test('keeps the icons of 116 typical group names', () {
      // Words added to tool/group_icons.txt later must not change these.
      const names = {
        'Urlaub Italien': 'luggage',
        'WG Kasse': 'home',
        'Skiing 2027': 'downhill_skiing',
        'Geburtstag Anna': 'cake',
        'Autor': 'category',
        'Spieleabend': 'casino',
        'Mallorca 2026': 'category',
        'Sommerurlaub': 'sunny',
        'Junggesellenabschied': 'celebration',
        'JGA Tom': 'celebration',
        'Hochzeit Lisa & Ben': 'favorite',
        'Weihnachten': 'redeem',
        'Silvester': 'celebration',
        'Abi-Fahrt': 'category',
        'Klassenfahrt': 'school',
        'Betriebsausflug': 'directions_car',
        'Teamevent': 'event',
        'Büro Kaffeekasse': 'work',
        'Mittagessen Büro': 'local_dining',
        'Fußball Verein': 'sports_soccer',
        'Tennis Club': 'sports_tennis',
        'Laufgruppe': 'directions_run',
        'Kegelclub': 'sports',
        'Stammtisch': 'sports_bar',
        'Grillabend': 'outdoor_grill',
        'Camping Holland': 'festival',
        'Roadtrip USA': 'directions_car',
        'Städtetrip Paris': 'location_city',
        'Wochenende Berlin': 'weekend',
        'Hüttenwochenende': 'weekend',
        'Ferienhaus Dänemark': 'cottage',
        'Ostsee': 'water',
        'Bodensee': 'water',
        'Familie': 'family_restroom',
        'Oma Geburtstag': 'elderly',
        'Kindergarten': 'child_care',
        'Elternabend': 'family_restroom',
        'Haushalt': 'home',
        'Einkauf': 'local_grocery_store',
        'Miete': 'home',
        'Nebenkosten': 'receipt_long',
        'Netflix Abo': 'subscriptions',
        'Spotify Family': 'family_restroom',
        'Konzert': 'headset_mic',
        'Festival 2027': 'festival',
        'Kinoabend': 'movie',
        'Pizza Friday': 'local_pizza',
        'Sushi Night': 'rice_bowl',
        'Brunch': 'brunch_dining',
        'Book club': 'auto_stories',
        'Flat expenses': 'home',
        'Rent': 'home',
        'Groceries': 'local_grocery_store',
        'Ski trip': 'downhill_skiing',
        'Bachelor party': 'celebration',
        'Wedding': 'favorite',
        'Honeymoon': 'favorite',
        'Road trip': 'directions_car',
        'Camping': 'festival',
        'Beach weekend': 'beach_access',
        'Movie night': 'movie',
        'Game night': 'casino',
        'LAN Party': 'sports_esports',
        'Poker': 'casino',
        'D&D Gruppe': 'groups',
        'Kartenspiel': 'casino',
        'Laden': 'storefront',
        'Hundesitter': 'pets',
        'Katzenfutter': 'pets',
        'Pferd': 'category',
        'Reitstall': 'category',
        'Segeltörn': 'sailing',
        'Tauchurlaub': 'luggage',
        'Bergtour Alpen': 'hiking',
        'Wandern Harz': 'hiking',
        'Fahrradtour': 'directions_bike',
        'Umzug': 'moving',
        'Renovierung': 'construction',
        'Baumarkt': 'hardware',
        'Garten': 'yard',
        'Auto': 'directions_car',
        'Autoreparatur': 'handyman',
        'Tanken': 'directions_car',
        'Projekt X': 'work',
        'Startup': 'rocket_launch',
        'Hackathon': 'code',
        'Studium': 'school',
        'Uni': 'school',
        'WG': 'home',
        'Party 🎉': 'celebration',
        '🍕': 'category',
        '': 'category',
        'Sauna': 'spa',
        'Spa Tag': 'spa',
        'Krankenhaus': 'local_hospital',
        'Apotheke': 'medication',
        'Geschenk Mama': 'redeem',
        'Wichteln': 'redeem',
        'Ostern': 'egg',
        'Karneval': 'theater_comedy',
        'Oktoberfest': 'sports_bar',
        'Weinprobe': 'wine_bar',
        'Bierabend': 'sports_bar',
        'Kaffeeklatsch': 'local_cafe',
        'Taxi': 'local_taxi',
        'Flughafen': 'flight',
        'Paris': 'category',
        'Lisbon trip': 'luggage',
        'Arbeit': 'work',
        'Golf Wochenende': 'sports_golf',
        'See you in Rome': 'category',
        'Mama & Papa': 'category',
        'Team Lunch': 'local_dining',
        'Office party': 'work',
        'Kids': 'family_restroom',
        'Dinner club': 'restaurant',
      };
      for (final MapEntry(key: name, value: icon) in names.entries) {
        expect(automaticIcon(name), icon, reason: name);
      }
      expect(names, hasLength(116));
    });

    test('stays right for many names typed one after the other', () {
      for (var i = 0; i < 1000; i++) {
        expect(automaticIcon('Ski $i'), 'downhill_skiing');
      }
      expect(automaticIcon('Pizza'), 'local_pizza');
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

    test('matches inside a word only from five letters on', () {
      // "hund" is in "thunder", "fahrr" in "Fahrrad".
      expect(ids('hund'), isNot(contains('thunderstorm')));
      expect(ids('fahrr'), contains('directions_bike'));
    });

    test('does not search the technical names of the icons', () {
      expect(ids('local'), isEmpty);
      expect(ids('directions'), isEmpty);
    });

    test('finds birds in nature, without the logo icon', () {
      expect(groupIconNamed('flutter_dash'), isNull);
      expect(ids('vogel').first, 'nature');
      expect(automaticIcon('Vogelbeobachtung'), 'nature');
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
