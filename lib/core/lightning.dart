import 'dart:convert';
import 'dart:io';

/// Lightning addresses look like e-mail addresses: name@domain. Returns the
/// address in lower case, or null if [text] is not one.
String? normalizeLightningAddress(String text) {
  final t = text.trim().toLowerCase();
  final ok = RegExp(r'^[a-z0-9._+-]+@[a-z0-9-]+(\.[a-z0-9-]+)+$').hasMatch(t);
  return ok && t.length <= 200 ? t : null;
}

/// What was pasted or scanned where a Lightning address is expected.
sealed class AddressInput {}

class AddressFound extends AddressInput {
  AddressFound(this.address);
  final String address;
}

/// An LNURL (lnurl1…): it names a wallet, but is not name@domain.
class AddressIsLnurl extends AddressInput {}

class AddressInvalid extends AddressInput {}

/// Reads a Lightning address from a QR code or the clipboard. Accepts
/// "name@domain", "lightning:name@domain" (any case) and surrounding white
/// space.
AddressInput parseAddressInput(String text) {
  var t = text.trim();
  if (t.toLowerCase().startsWith('lightning:')) {
    t = t.substring('lightning:'.length).trim();
  }
  if (t.toLowerCase().startsWith('lnurl1')) return AddressIsLnurl();
  final address = normalizeLightningAddress(t);
  return address == null ? AddressInvalid() : AddressFound(address);
}

/// Sats for [minor] units (cents) of a currency at [pricePerBtc] in that
/// currency. Rounded up, so the recipient does not get less.
int satsFor(int minor, double pricePerBtc) {
  if (minor <= 0 || pricePerBtc <= 0) {
    throw ArgumentError('amount and price must be positive');
  }
  // Whole sats: minor / 100 / price * 1e8 = minor * 1e6 / price.
  return (minor * 1000000 / pricePerBtc).ceil();
}

/// Currencies the price source knows.
const priceCurrencies = {'USD', 'EUR', 'GBP', 'CAD', 'CHF', 'AUD', 'JPY'};

/// What the app hands to the wallet.
class LightningPayment {
  const LightningPayment.invoice(this.uri, this.sats) : withAmount = true;
  const LightningPayment.addressOnly(this.uri)
    : sats = null,
      withAmount = false;

  /// lightning:... for the wallet.
  final Uri uri;

  /// Estimated sats, when an invoice with the amount was made.
  final int? sats;

  /// False when the wallet gets only the address and the user has to enter
  /// the amount.
  final bool withAmount;
}

typedef GetJson = Future<Map<String, Object?>> Function(Uri uri);

/// Prepares a payment to a Lightning address. Only two hosts are asked:
/// the price source and the recipient's domain (LNURL-pay).
class LightningPay {
  LightningPay({GetJson? getJson, Uri? priceSource})
    : _getJson = getJson ?? _httpGetJson,
      _priceSource =
          priceSource ?? Uri.parse('https://mempool.space/api/v1/prices');

  final GetJson _getJson;
  final Uri _priceSource;

  /// An invoice for [minor] units of [currency] to [address], or the bare
  /// address if anything on the way fails.
  Future<LightningPayment> prepare({
    required String address,
    required int minor,
    required String currency,
  }) async {
    final bare = LightningPayment.addressOnly(Uri.parse('lightning:$address'));
    try {
      if (!priceCurrencies.contains(currency)) return bare;
      final prices = await _getJson(_priceSource);
      final price = prices[currency];
      if (price is! num || price <= 0) return bare;
      final sats = satsFor(minor, price.toDouble());

      final at = address.indexOf('@');
      final lnurlp = Uri.https(
        address.substring(at + 1),
        '/.well-known/lnurlp/${address.substring(0, at)}',
      );
      final pay = await _getJson(lnurlp);
      final callback = pay['callback'];
      final min = pay['minSendable'];
      final max = pay['maxSendable'];
      if (pay['tag'] != 'payRequest' || callback is! String) return bare;
      final msat = sats * 1000;
      if (min is num && msat < min) return bare;
      if (max is num && msat > max) return bare;
      final cb = Uri.parse(callback);
      if (cb.scheme != 'https') return bare;
      final answer = await _getJson(
        cb.replace(queryParameters: {...cb.queryParameters, 'amount': '$msat'}),
      );
      final pr = answer['pr'];
      if (pr is! String || !pr.toLowerCase().startsWith('ln')) return bare;
      return LightningPayment.invoice(Uri.parse('lightning:$pr'), sats);
    } catch (_) {
      return bare;
    }
  }
}

Future<Map<String, Object?>> _httpGetJson(Uri uri) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    final req = await client.getUrl(uri);
    final res = await req.close().timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) throw HttpException('${res.statusCode}');
    final text = await res.transform(utf8.decoder).join();
    return (jsonDecode(text) as Map).cast();
  } finally {
    client.close(force: true);
  }
}
