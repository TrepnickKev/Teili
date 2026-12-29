import 'group_icon_table.dart';
import 'group_style.dart';

export 'group_icon_table.dart';

/// One icon a group can have, with words to find it by in English and
/// German. The first word of each language is its name there.
class GroupIconInfo {
  const GroupIconInfo(this.id, this.section, this.en, this.de);

  /// The name of the Material icon, stable, synced with the group.
  final String id;
  final IconSection section;
  final List<String> en;
  final List<String> de;

  /// The name of the icon in German or else English, with a capital first
  /// letter.
  String label(String languageCode) {
    final w = languageCode == 'de' ? de.first : en.first;
    return w[0].toUpperCase() + w.substring(1);
  }
}

/// The icon of a group whose name says nothing about it, the one groups of
/// the kind Other had.
const neutralGroupIcon = 'category';

final _byId = {for (final i in groupIcons) i.id: i};

/// The icon of that id, or null for none or one this version doesn't know.
GroupIconInfo? groupIconNamed(Object? id) => _byId[id];

/// The icon each kind of earlier versions showed, so their groups keep it.
String? kindIcon(GroupType t) => switch (t) {
  GroupType.travel => 'flight',
  GroupType.trip => 'directions_car',
  GroupType.home => 'home',
  GroupType.couple => 'favorite',
  GroupType.family => 'family_restroom',
  GroupType.friends => 'groups',
  GroupType.party => 'celebration',
  GroupType.food => 'restaurant',
  GroupType.sports => 'sports_soccer',
  GroupType.work => 'work',
  GroupType.gaming => 'sports_esports',
  GroupType.crafts => 'palette',
  GroupType.handyman => 'handyman',
  GroupType.other => null,
};

/// [text] in lower case with umlauts written out, other accents left off
/// and everything but letters and digits made a space, so that "Gepäck",
/// "gepaeck" and "GEPÄCK" are the same.
String foldForIcons(String text) {
  final out = StringBuffer();
  var space = true;
  for (final c in text.toLowerCase().runes) {
    final plain =
        (c >= 0x61 && c <= 0x7a) || (c >= 0x30 && c <= 0x39); // a-z, 0-9
    final s = plain ? String.fromCharCode(c) : _folded[String.fromCharCode(c)];
    if (s == null) {
      if (!space) out.write(' ');
      space = true;
    } else {
      out.write(s);
      space = false;
    }
  }
  return out.toString().trimRight();
}

const _folded = {
  'ä': 'ae', 'ö': 'oe', 'ü': 'ue', 'ß': 'ss', //
  'á': 'a', 'à': 'a', 'â': 'a', 'å': 'a', 'ã': 'a', //
  'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', //
  'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i', //
  'ó': 'o', 'ò': 'o', 'ô': 'o', 'õ': 'o', 'ø': 'o', //
  'ú': 'u', 'ù': 'u', 'û': 'u', 'ç': 'c', 'ñ': 'n',
};

/// Every keyword in both languages, folded, with its icon. An earlier icon
/// keeps a keyword it shares with a later one.
final Map<String, GroupIconInfo> _keywords = () {
  final m = <String, GroupIconInfo>{};
  for (final i in groupIcons) {
    for (final w in [...i.en, ...i.de]) {
      m.putIfAbsent(foldForIcons(w), () => i);
    }
  }
  return m;
}();

/// Endings a word may have beyond its keyword, such as plurals.
const _endings = ['s', 'es', 'e', 'en', 'n', 'er', 'ern'];

/// The icons of recent names. New group asks for every name as it is
/// typed, so the cache starts over once it is full.
final _auto = <String, String>{};
const _autoLimit = 256;

/// The icon a group of that name gets when no one chose one. The same on
/// every phone, whatever its language, since both languages count.
///
/// Whole words and phrases come first, then a word with a plural ending,
/// then a keyword at the end or start of a longer word, as in German
/// compounds. Within each step the earliest word in the name wins, then the
/// longest keyword. A keyword at the start of a word counts only if it is
/// long enough or the rest is a keyword too, so "Autor" is no car.
String automaticIcon(String name) {
  final known = _auto[name];
  if (known != null) return known;
  if (_auto.length >= _autoLimit) _auto.clear();
  return _auto[name] = _match(foldForIcons(name)) ?? neutralGroupIcon;
}

String? _match(String folded) {
  final words = [
    for (final w in folded.split(' '))
      if (w.isNotEmpty && !RegExp(r'^\d+$').hasMatch(w)) w,
  ];
  if (words.isEmpty) return null;

  // Whole words and phrases of several words.
  final padded = ' ${words.join(' ')} ';
  GroupIconInfo? best;
  var bestAt = 0, bestLength = 0;
  for (final MapEntry(key: k, value: icon) in _keywords.entries) {
    final at = padded.indexOf(' $k ');
    if (at < 0) continue;
    if (best == null ||
        at < bestAt ||
        (at == bestAt && k.length > bestLength)) {
      best = icon;
      bestAt = at;
      bestLength = k.length;
    }
  }
  if (best != null) return best.id;

  // A word with an ending, such as "Pizzas" or "Bücher".
  for (final w in words) {
    for (final e in _endings) {
      if (w.length > e.length + 2 && w.endsWith(e)) {
        final hit = _keywords[w.substring(0, w.length - e.length)];
        if (hit != null) return hit.id;
      }
    }
  }

  // A keyword at the end of a longer word, the main part of a compound
  // such as "Kartenspiel", then one at its start, as in "Spieleabend".
  for (final w in words) {
    String? end, start;
    var endLength = 0, startLength = 0;
    for (final MapEntry(key: k, value: icon) in _keywords.entries) {
      if (k.contains(' ') || k.length < 4 || k.length > w.length - 3) {
        continue;
      }
      if (w.endsWith(k) && k.length > endLength) {
        end = icon.id;
        endLength = k.length;
      }
      if (w.startsWith(k) &&
          k.length > startLength &&
          (k.length >= 5 || _keywords.containsKey(w.substring(k.length)))) {
        start = icon.id;
        startLength = k.length;
      }
    }
    if (end != null) return end;
    if (start != null) return start;
  }
  return null;
}

/// The folded words of each icon in [groupIcons], made once. The technical
/// names of the icons are left out, since words like "local" fit many.
final List<List<String>> _searchWords = [
  for (final icon in groupIcons)
    [
      for (final w in [...icon.en, ...icon.de]) foldForIcons(w),
    ],
];

/// How long a search word has to be to match inside a keyword, so that
/// "hund" finds no "thunder" while "fahrr" still finds "Fahrrad".
const _insideFrom = 5;

/// The icons for a search, best first: a keyword that is the search, then
/// one that starts with it, then one that has it inside, which counts only
/// for longer search words. Every word of the search has to be found. Both
/// languages count, whatever the app's is.
List<GroupIconInfo> searchIcons(String query) {
  final parts = foldForIcons(query).split(' ').where((p) => p.isNotEmpty);
  if (parts.isEmpty) return groupIcons;
  final scored = <(int, int, GroupIconInfo)>[];
  for (final (index, icon) in groupIcons.indexed) {
    final words = _searchWords[index];
    var score = 0;
    for (final p in parts) {
      var best = 0;
      for (final w in words) {
        final s = w == p
            ? 3
            : w.startsWith(p) || w.contains(' $p')
            ? 2
            : p.length >= _insideFrom && w.contains(p)
            ? 1
            : 0;
        if (s > best) best = s;
      }
      if (best == 0) {
        score = 0;
        break;
      }
      score += best;
    }
    if (score > 0) scored.add((score, index, icon));
  }
  scored.sort((a, b) => a.$1 != b.$1 ? b.$1 - a.$1 : a.$2 - b.$2);
  return [for (final s in scored) s.$3];
}
