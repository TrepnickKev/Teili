import 'package:flutter_test/flutter_test.dart';
import 'package:teili/core/receipt_parser.dart';

void main() {
  final today = DateTime(2026, 12, 21);
  ReceiptGuess parse(String text) => parseReceipt(text, today: today);

  test('amounts in German and English formats', () {
    expect(amountsIn('Summe EUR 23,40'), [2340]);
    expect(amountsIn('TOTAL \$1,234.56'), [123456]);
    expect(amountsIn('Gesamt 1.234,56 €'), [123456]);
    expect(amountsIn('12.34 12,3 4,567'), [1234]);
    expect(amountsIn('Datum 21.12.2026 12:30'), isEmpty);
    expect(amountsIn('Pfand 0,25-  Rabatt -1,00'), isEmpty);
    expect(amountsIn('2 x 1,99   3,98'), [199, 398]);
    expect(amountsIn('SUMME 23 ,40'), [2340]);
  });

  test('a German supermarket receipt', () {
    final g = parse('''
REWE Markt GmbH
Hauptstr. 12
80331 München
Tel. 089 123456
EUR
BIO BANANEN          1,99 B
VOLLMILCH 3,5%       1,15 B
BROT                 2,49 B
2 x 0,89
BUTTER               1,78 B
PFAND                0,25-
--------------------------
SUMME           EUR  7,16
Geg. BAR        EUR 10,00
Rückgeld BAR    EUR  2,84
MwSt  Netto   Steuer  Brutto
B 7%  6,69    0,47    7,16
21.12.2026  12:31  Bon-Nr. 4711
''');
    expect(g.amount, 716);
    expect(g.title, 'REWE Markt GmbH');
    expect(g.date, DateTime(2026, 12, 21));
  });

  test('a restaurant bill with the total on the next line', () {
    final g = parse('''
** Trattoria Da Luigi **
Leopoldstraße 40, 80802 München
Rechnung Nr. 1234     Tisch 7
Datum: 19.12.26
1 Pizza Margherita    9,50
1 Pasta Carbonara    12,90
2 Apfelschorle        7,00
Zwischensumme        29,40
Gesamtbetrag
29,40 EUR
inkl. MwSt 19% 4,69
Vielen Dank!
''');
    expect(g.amount, 2940);
    expect(g.title, 'Trattoria Da Luigi');
    expect(g.date, DateTime(2026, 12, 19));
  });

  test('an English receipt', () {
    final g = parse('''
CORNER COFFEE CO.
221B Baker Street
London NW1 6XE
12/11/2026 08:14
Flat White        3.40
Croissant         2.85
Subtotal          6.25
VAT 20%           1.04
TOTAL             £6.25
Card              £6.25
Thank you
''');
    expect(g.amount, 625);
    expect(g.title, 'CORNER COFFEE CO.');
    expect(g.date, DateTime(2026, 11, 12));
  });

  test('noisy text still finds the total, or says nothing', () {
    final g = parse('''
~ .,. ;
1| \\ ~~ BAKERY BECKER '
Brötchen 6 x 0,45   2,70
Kuchen , 3,20
S U M M E  5 , 90
EC-Karte   5,90
''');
    // "S U M M E" is lost to OCR, so the card payment names the total.
    expect(g.amount, 590);
    expect(g.title, 'BAKERY BECKER');

    // Only prices, no word: the largest in the lower part.
    expect(parse('Kiosk am Eck\nCola 2,50\nChips 1,99\n4,49').amount, 449);

    final none = parse('~~ ;; ..\n|||');
    expect(none.isEmpty, isTrue);
  });

  test('a date in the future or too old is left out', () {
    expect(parse('Shop\nDatum 24.12.2026\nSumme 1,00').date, isNull);
    expect(parse('Shop\n01.01.2020\nSumme 1,00').date, isNull);
    expect(parse('Shop\n2026-12-01\nSumme 1,00').date, DateTime(2026, 12, 1));
    // Only month first can be right.
    expect(parse('Shop\n11/30/2026\nTotal 1.00').date, DateTime(2026, 11, 30));
  });

  test('a total line that names the tax is still the total', () {
    final g = parse('''
Café Mondschein
Zwischensumme        25,00
Trinkgeld             4,40
Gesamt inkl. MwSt.   29,40
Geg. BAR             50,00
''');
    expect(g.amount, 2940);
    expect(parse('Shop\nA 7,16\nSumme Brutto 7,16\nMwSt 0,47').amount, 716);
    expect(parse('Shop\nTea 6.25\nTOTAL incl. VAT 6.25').amount, 625);
  });

  test('without a total line, cash given less change is the total', () {
    final g = parse('''
Kiosk Nord
Cola                  2,50
Brezel                4,66
Geg. BAR         EUR 10,00
Rückgeld BAR     EUR  2,84
''');
    expect(g.amount, 716);
    // Paid by card, the card payment is the total.
    expect(parse('Shop\nA 3,00\nB 4,16\nEC-Karte 7,16\nBAR 0,00').amount, 716);
  });

  test('a subtotal with a hyphen is no total', () {
    final g = parse('''
Corner Store
Sub-Total            10.00
Discount             -2.00
Total                 8.00
''');
    expect(g.amount, 800);
    expect(parse('Laden\nZwischen-Summe 12,00\nSumme 11,00').amount, 1100);
  });

  test('shop names with address words inside are kept', () {
    for (final name in [
      'Hotel Adlon',
      'Metzgerei Wurst',
      'Sparkasse Café',
      'Kunsthalle Bistro',
      'Datenburger',
    ]) {
      expect(parse('$name\nSumme 5,00').title, name);
    }
    // Real address lines are still skipped.
    expect(
      parse('Hauptstr. 12\nTel. 089 1234\nUSt-IdNr. DE123\nEis Café\n').title,
      'Eis Café',
    );
  });

  group('PDF pages', () {
    // Reads the pages of a PDF whose page [total] names the total, and
    // answers the pages read.
    Future<List<int>> pagesRead(int count, {int? total}) async {
      final read = <int>[];
      await readPdfPages(count, (page) async {
        read.add(page);
        return page == total ? 'Rechnungsbetrag 200,90' : 'AGB';
      });
      return read..sort();
    }

    test('a short one is read whole', () async {
      expect(await pagesRead(0), isEmpty);
      expect(await pagesRead(1, total: 0), [0]);
      expect(await pagesRead(3, total: 2), [0, 2]);
      expect(await pagesRead(3, total: 1), [0, 1, 2]);
    });

    test('the first page and backwards until the total', () async {
      expect(await pagesRead(12, total: 11), [0, 11]);
      // Two pages of terms after the total.
      expect(await pagesRead(5, total: 2), [0, 2, 3, 4]);
    });

    test('at most five pages', () async {
      expect(await pagesRead(40), [0, 36, 37, 38, 39]);
      expect(await pagesRead(40, total: 3), [0, 36, 37, 38, 39]);
    });

    test('the texts come in page order', () async {
      final texts = await readPdfPages(4, (page) async => 'Seite $page');
      expect(texts, ['Seite 0', 'Seite 1', 'Seite 2', 'Seite 3']);
    });

    test('a running total does not count as the total', () {
      expect(namesTotal('Übertrag 192,90'), isFalse);
      expect(namesTotal('Zwischensumme 33,30'), isFalse);
      expect(namesTotal('Rechnungsbetrag 234,60 EUR'), isTrue);
    });
  });

  test('an invoice over several pages', () {
    final g = parseReceiptPages([
      '''
Stadtwerke Musterstadt
Rechnungsdatum 15.12.2026
Strom Grundpreis       12,50
Arbeitspreis          180,40
Übertrag              192,90
''',
      '''
Übertrag              192,90
Zählermiete             8,00
Rechnungsbetrag       200,90
''',
    ], today: today);
    expect(g.amount, 20090);
    expect(g.title, 'Stadtwerke Musterstadt');
    expect(g.date, DateTime(2026, 12, 15));
    expect(parseReceiptPages(const []).isEmpty, isTrue);
  });
}
