/// What a receipt photo's text says about the bill, as far as it can tell.
/// Every part may be missing. Nothing here is saved on its own, the bill
/// screen only fills it in for the person to check.
class ReceiptGuess {
  const ReceiptGuess({this.amount, this.title, this.date});

  /// The total in minor units, such as 2340 for 23,40.
  final int? amount;

  /// The shop's name, from the top of the receipt.
  final String? title;

  /// The day on the receipt.
  final DateTime? date;

  bool get isEmpty => amount == null && title == null && date == null;
}

/// The most pages of a PDF that are read.
const pdfMaxPages = 5;

/// Reads the pages of a PDF with [count] pages that matter for the receipt,
/// with [read] for one page, counted from 0, and answers their texts in
/// page order. The first page, with the shop and the date, and then from
/// the last page backwards until one names the total, as terms or other
/// pages often follow it. At most [pdfMaxPages] pages.
Future<List<String>> readPdfPages(
  int count,
  Future<String> Function(int page) read,
) async {
  if (count <= 0) return const [];
  final texts = <int, String>{0: await read(0)};
  for (var i = count - 1; i > 0 && texts.length < pdfMaxPages; i--) {
    final text = await read(i);
    texts[i] = text;
    if (namesTotal(text)) break;
  }
  return [for (final i in texts.keys.toList()..sort()) texts[i]!];
}

/// Reads the pages' texts of a PDF as one receipt, in order.
ReceiptGuess parseReceiptPages(List<String> pages, {DateTime? today}) =>
    parseReceipt(pages.join('\n'), today: today);

/// Whether a line of [text] names the total of the bill.
bool namesTotal(String text) => text
    .split('\n')
    .any((l) => _hasWord(l, _totalWords) && !_hasWord(l, _neverTotalWords));

/// Reads the total, the shop and the date from a receipt's OCR text, in
/// German and English. Amounts may be written 12,34, 1.234,56, 12.34 or
/// 1,234.56, with or without a currency.
ReceiptGuess parseReceipt(String text, {DateTime? today}) {
  final lines = text
      .split(RegExp(r'\r?\n'))
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .toList();
  return ReceiptGuess(
    amount: _total(lines),
    title: _shop(lines),
    date: _date(lines, today ?? DateTime.now()),
  );
}

// Words on the line with the total, strongest first. Matched as whole words
// in upper case, with OCR's usual mix-ups of umlauts left out.
const _totalWords = [
  'ZU ZAHLEN',
  'ZAHLBETRAG',
  'RECHNUNGSBETRAG',
  'ENDSUMME',
  'GESAMTBETRAG',
  'GESAMTSUMME',
  'GESAMT',
  'SUMME',
  'ENDBETRAG',
  'BETRAG',
  'GRAND TOTAL',
  'AMOUNT DUE',
  'TOTAL AMOUNT',
  'BALANCE DUE',
  'TOTAL',
];

// Paid by card, with the total again.
const _cardWords = [
  'EC',
  'EC-KARTE',
  'GIROCARD',
  'KARTE',
  'KARTENZAHLUNG',
  'VISA',
  'MASTERCARD',
  'CARD',
];

// Paid in cash, often more than the total.
const _cashWords = ['BAR', 'GEGEBEN', 'CASH'];

// What came back from a cash payment.
const _changeWords = ['RÜCKGELD', 'RUECKGELD', 'RUCKGELD', 'ZURÜCK', 'CHANGE'];

// Lines with amounts that are never the total, also when a total word is in
// them, such as Sub-Total.
const _neverTotalWords = [
  'ZWISCHENSUMME',
  'ZWISCHEN-SUMME',
  'ZWISCHEN SUMME',
  'SUBTOTAL',
  'SUB-TOTAL',
  'SUB TOTAL',
  'RABATT',
  'PFAND',
  // Carried over from one page of an invoice to the next.
  'ÜBERTRAG',
  'UEBERTRAG',
  'CARRIED FORWARD',
  'GUTSCHEIN',
  ..._changeWords,
];

// Words that often stand beside the total, as in Gesamt inkl. MwSt, but on
// a line of their own are no total.
const _besideTotalWords = [
  'MWST',
  'UST',
  'NETTO',
  'BRUTTO',
  'STEUER',
  'VAT',
  'TAX',
  'TIP',
  'TRINKGELD',
];

bool _hasWord(String line, List<String> words) {
  final upper = line.toUpperCase();
  for (final w in words) {
    final pattern = RegExp('(^|[^A-ZÄÖÜ])${RegExp.escape(w)}(?![A-ZÄÖÜ])');
    if (pattern.hasMatch(upper)) return true;
  }
  return false;
}

// An amount with exactly two decimals, such as 12,34, 1.234,56, 12.34 or
// 1,234.56. OCR often puts a space around the decimal mark.
final _amountPattern = RegExp(
  r'(?<![\d.,])(-?)(\d{1,3}(?:[.,]\d{3})+|\d+)\s?([.,])\s?(\d{2})(?![\d.,]*\d)',
);

/// The amounts on [line] in minor units, positive only.
List<int> amountsIn(String line) {
  final out = <int>[];
  for (final m in _amountPattern.allMatches(line)) {
    // Negative, such as a discount or returned deposit, 0,25- in German.
    if (m.group(1) == '-') continue;
    if (m.end < line.length && line[m.end] == '-') continue;
    final whole = m.group(2)!.replaceAll(RegExp(r'[.,]'), '');
    final value = int.tryParse(whole);
    if (value == null) continue;
    final minor = value * 100 + int.parse(m.group(4)!);
    if (minor > 0 && minor < 100000000) out.add(minor);
  }
  return out;
}

int? _total(List<String> lines) {
  // A line with one of [words], and its amount there or on the next line,
  // where OCR often puts the column with the prices.
  List<int> amountsBy(List<String> words, {List<String> skip = const []}) {
    final found = <int>[];
    for (var i = 0; i < lines.length; i++) {
      if (_hasWord(lines[i], _neverTotalWords)) continue;
      if (_hasWord(lines[i], skip)) continue;
      if (!_hasWord(lines[i], words)) continue;
      final here = amountsIn(lines[i]);
      if (here.isNotEmpty) {
        found.add(here.last);
      } else if (i + 1 < lines.length &&
          !_hasWord(lines[i + 1], _neverTotalWords)) {
        final next = amountsIn(lines[i + 1]);
        if (next.isNotEmpty) found.add(next.first);
      }
    }
    return found;
  }

  int largest(List<int> a) => a.reduce((x, y) => x > y ? x : y);

  // The total words name the total, of which the largest is the one for the
  // whole bill, as on Netto Summe and Brutto Summe.
  final totals = amountsBy(_totalWords);
  if (totals.isNotEmpty) return largest(totals);

  // Paid by card, the payment is the total.
  final card = amountsBy(_cardWords, skip: _cashWords);
  if (card.isNotEmpty) return largest(card);

  // Paid in cash, what was given less what came back.
  final cash = amountsBy(_cashWords);
  if (cash.isNotEmpty) {
    final given = largest(cash);
    final change = <int>[
      for (final line in lines)
        if (_hasWord(line, _changeWords)) ...amountsIn(line),
    ];
    if (change.isNotEmpty && largest(change) < given) {
      return given - largest(change);
    }
    return given;
  }

  // No word to go by. The largest amount in the lower part, which is where
  // the total stands.
  final start = lines.length ~/ 3;
  int? best;
  for (var i = start; i < lines.length; i++) {
    if (_hasWord(lines[i], _neverTotalWords)) continue;
    if (_hasWord(lines[i], _besideTotalWords)) continue;
    if (_hasWord(lines[i], _cashWords)) continue;
    for (final a in amountsIn(lines[i])) {
      if (best == null || a > best) best = a;
    }
  }
  return best;
}

final _letters = RegExp(r'\p{L}', unicode: true);

// Lines of an address, a phone number, a web address or the receipt's own
// heading. Street words end a word, as in Hauptstr. or Marktplatz, the
// others are whole words, so Hotel or Sparkasse still count as names.
final _notShopName = RegExp(
  r'((STR\.|STRASSE|STRAßE|PLATZ|WEG|ALLEE)(?![A-ZÄÖÜß])'
  r'|(?<![A-ZÄÖÜß])(STREET|ROAD|AVE|TEL|FAX|WWW|HTTP|STEUER|STEUERNR|KASSE|BON|BELEG|RECHNUNG|QUITTUNG|RECEIPT|INVOICE|DATUM|DATE|WILLKOMMEN|WELCOME)(?![A-ZÄÖÜß])'
  r'|@|\.DE\b|\.COM\b)',
  caseSensitive: false,
);

// The VAT id, USt-IdNr. or UST-ID, as a whole word in its own spelling.
final _vatId = RegExp(r'(?<![A-Za-zÄÖÜäöüß])(USt|UST)(?![a-zäöüß])');

String? _shop(List<String> lines) {
  for (final raw in lines.take(6)) {
    // Without the specks OCR finds around the name, words with no letter.
    final words = raw.split(RegExp(r'\s+'));
    while (words.isNotEmpty && !_letters.hasMatch(words.first)) {
      words.removeAt(0);
    }
    while (words.isNotEmpty && !_letters.hasMatch(words.last)) {
      words.removeLast();
    }
    final line = words
        .join(' ')
        .replaceAll(RegExp(r'^[^\p{L}0-9]+', unicode: true), '')
        .replaceAll(RegExp(r'[^\p{L}0-9.)!&]+$', unicode: true), '');
    if (_letters.allMatches(line).length < 3) continue;
    // Mostly letters, not an address, a phone number, a web address or the
    // receipt's own heading.
    final digits = RegExp(r'\d').allMatches(line).length;
    if (digits > line.length / 3) continue;
    if (RegExp(r'\b\d{4,5}\s+\p{L}', unicode: true).hasMatch(line)) continue;
    if (_notShopName.hasMatch(line) || _vatId.hasMatch(line)) continue;
    if (amountsIn(line).isNotEmpty) continue;
    return line.length > 40 ? line.substring(0, 40).trim() : line;
  }
  return null;
}

DateTime? _date(List<String> lines, DateTime today) {
  final latest = DateTime(today.year, today.month, today.day + 1);
  final earliest = DateTime(today.year - 2, today.month, today.day);
  DateTime? valid(int y, int m, int d) {
    if (y < 100) y += 2000;
    if (m < 1 || m > 12 || d < 1 || d > 31) return null;
    final date = DateTime(y, m, d);
    // DateTime rolls 31.02. over to March, which is not on any receipt.
    if (date.month != m || date.day != d) return null;
    if (date.isAfter(latest) || date.isBefore(earliest)) return null;
    return date;
  }

  final iso = RegExp(r'(?<!\d)(\d{4})-(\d{1,2})-(\d{1,2})(?!\d)');
  final dotted = RegExp(
    r'(?<!\d)(\d{1,2})\.\s?(\d{1,2})\.\s?(\d{4}|\d{2})(?!\d)',
  );
  final slashed = RegExp(r'(?<!\d)(\d{1,2})/(\d{1,2})/(\d{4}|\d{2})(?!\d)');
  for (final line in lines) {
    for (final m in iso.allMatches(line)) {
      final d = valid(
        int.parse(m.group(1)!),
        int.parse(m.group(2)!),
        int.parse(m.group(3)!),
      );
      if (d != null) return d;
    }
    for (final m in dotted.allMatches(line)) {
      final d = valid(
        int.parse(m.group(3)!),
        int.parse(m.group(2)!),
        int.parse(m.group(1)!),
      );
      if (d != null) return d;
    }
    for (final m in slashed.allMatches(line)) {
      final a = int.parse(m.group(1)!);
      final b = int.parse(m.group(2)!);
      final y = int.parse(m.group(3)!);
      // Day first as in Britain, unless only month first can be right.
      final d = valid(y, b, a) ?? valid(y, a, b);
      if (d != null) return d;
    }
  }
  return null;
}
