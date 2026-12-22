import 'dart:convert';
import 'dart:io';

/// Lightning addresses look like e-mail addresses: name@domain. Returns the
/// address in lower case, or null if [text] is not one.
String? normalizeLightningAddress(String text) {
  final t = text.trim().toLowerCase();
  final ok = RegExp(r'^[a-z0-9._+-]+@[a-z0-9-]+(\.[a-z0-9-]+)+$').hasMatch(t);
  return ok && t.length <= 200 ? t : null;
}

// LNURL (LUD-01): an https URL, bech32-encoded with the prefix "lnurl".
// LNURLs are longer than bech32's 90-character limit, so none is applied.
const _charset = 'qpzry9x8gf2tvdw0s3jn54khce6mua7l';

int _polymod(List<int> values) {
  const gen = [0x3b6a57b2, 0x26508e6d, 0x1ea119fa, 0x3d4233dd, 0x2a1462b3];
  var chk = 1;
  for (final v in values) {
    final top = chk >> 25;
    chk = (chk & 0x1ffffff) << 5 ^ v;
    for (var i = 0; i < 5; i++) {
      if ((top >> i) & 1 == 1) chk ^= gen[i];
    }
  }
  return chk;
}

List<int> _hrpExpand(String hrp) => [
  for (final c in hrp.codeUnits) c >> 5,
  0,
  for (final c in hrp.codeUnits) c & 31,
];

List<int>? _convertBits(List<int> data, int from, int to, bool pad) {
  var acc = 0, bits = 0;
  final out = <int>[];
  final maxv = (1 << to) - 1;
  for (final v in data) {
    if (v < 0 || v >> from != 0) return null;
    acc = (acc << from) | v;
    bits += from;
    while (bits >= to) {
      bits -= to;
      out.add((acc >> bits) & maxv);
    }
  }
  if (pad) {
    if (bits > 0) out.add((acc << (to - bits)) & maxv);
  } else if (bits >= from || ((acc << (to - bits)) & maxv) != 0) {
    return null;
  }
  return out;
}

/// The URL inside an LNURL ("lnurl1…", any case), or null if it is not a
/// valid one or the URL is not https (http only for .onion).
Uri? decodeLnurl(String text) {
  final t = text.trim();
  if (t != t.toLowerCase() && t != t.toUpperCase()) return null;
  final s = t.toLowerCase();
  final sep = s.lastIndexOf('1');
  if (sep < 1 || s.substring(0, sep) != 'lnurl' || s.length - sep < 7) {
    return null;
  }
  final values = <int>[];
  for (final c in s.substring(sep + 1).split('')) {
    final v = _charset.indexOf(c);
    if (v < 0) return null;
    values.add(v);
  }
  if (_polymod([..._hrpExpand('lnurl'), ...values]) != 1) return null;
  final bytes = _convertBits(values.sublist(0, values.length - 6), 5, 8, false);
  if (bytes == null) return null;
  try {
    return _payUrl(Uri.parse(utf8.decode(bytes)));
  } catch (_) {
    return null;
  }
}

/// [url] as an LNURL in upper case, as wallets and QR codes use it.
String encodeLnurl(Uri url) {
  final data = _convertBits(utf8.encode(url.toString()), 8, 5, true)!;
  final values = [..._hrpExpand('lnurl'), ...data, 0, 0, 0, 0, 0, 0];
  final mod = _polymod(values) ^ 1;
  final checksum = [for (var i = 0; i < 6; i++) (mod >> 5 * (5 - i)) & 31];
  return 'lnurl1${[...data, ...checksum].map((v) => _charset[v]).join()}'
      .toUpperCase();
}

/// Only https, or http for a Tor .onion host.
Uri? _payUrl(Uri u) {
  if (u.host.isEmpty) return null;
  if (u.scheme == 'https') return u;
  if (u.scheme == 'http' && u.host.endsWith('.onion')) return u;
  return null;
}

/// Where a member can be paid: a Lightning address (name@domain) or an
/// LNURL-pay. Stored in lower case: "name@domain" or "lnurl1…".
///
/// Accepts what wallets put in QR codes and the clipboard: "name@domain",
/// "lightning:" in front of either, "LNURL1…" in any case, the LUD-17
/// "lnurlp://" form, and surrounding white space. Null when it is none of
/// these.
String? normalizePayTarget(String text) {
  var t = text.trim();
  if (t.toLowerCase().startsWith('lightning:')) {
    t = t.substring('lightning:'.length).trim();
  }
  if (t.length > 2000) return null;
  final lower = t.toLowerCase();
  if (lower.startsWith('lnurlp://')) {
    final rest = t.substring('lnurlp://'.length);
    final host = Uri.tryParse('https://$rest')?.host ?? '';
    final url = Uri.tryParse(
      '${host.endsWith('.onion') ? 'http' : 'https'}://$rest',
    );
    return url == null || _payUrl(url) == null
        ? null
        : encodeLnurl(url).toLowerCase();
  }
  if (lower.startsWith('lnurl1')) {
    return decodeLnurl(t) == null ? null : lower;
  }
  return normalizeLightningAddress(t);
}

bool isLnurl(String target) => target.startsWith('lnurl1');

/// The LNURL-pay URL for a target from [normalizePayTarget].
Uri payTargetUrl(String target) {
  if (isLnurl(target)) return decodeLnurl(target)!;
  final at = target.indexOf('@');
  final domain = target.substring(at + 1);
  final path = '/.well-known/lnurlp/${target.substring(0, at)}';
  // LUD-16: plain http for Tor onion services, which encrypt themselves.
  return domain.endsWith('.onion')
      ? Uri.http(domain, path)
      : Uri.https(domain, path);
}

/// How a target is shown: the address itself, or "LNURL …" and the last
/// eight characters.
String shortPayTarget(String target) => isLnurl(target)
    ? 'LNURL …${target.substring(target.length - 8).toUpperCase()}'
    : target;

/// What saving a pay target found out.
sealed class TargetCheck {}

/// Good to store. For an LNURL whose wallet names its Lightning address,
/// [target] is that address, which reads better.
class TargetOk extends TargetCheck {
  TargetOk(this.target);
  final String target;
}

/// It answers, but not with a pay request (e.g. withdraw or login).
class TargetNotPay extends TargetCheck {}

/// It could not be reached or did not answer properly.
class TargetUnreachable extends TargetCheck {}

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

/// Prepares a payment to a Lightning address or LNURL-pay. Only two hosts
/// are asked: the price source and the recipient's (LNURL-pay).
class LightningPay {
  LightningPay({GetJson? getJson, Uri? priceSource})
    : _getJson = getJson ?? httpGetJson,
      _priceSource =
          priceSource ?? Uri.parse('https://mempool.space/api/v1/prices');

  final GetJson _getJson;
  final Uri _priceSource;

  /// Checks a target before it is saved. A Lightning address is taken as
  /// it is; an LNURL is asked once and must be a pay request.
  Future<TargetCheck> check(String target) async {
    if (!isLnurl(target)) return TargetOk(target);
    final Map<String, Object?> pay;
    try {
      pay = await _getJson(payTargetUrl(target));
    } catch (_) {
      return TargetUnreachable();
    }
    if (pay['tag'] != 'payRequest') {
      return pay['tag'] is String ? TargetNotPay() : TargetUnreachable();
    }
    // LUD-16: the wallet may name its address in the metadata. Use it only
    // when it leads to the same pay request.
    final named = _identifier(pay['metadata']);
    if (named != null) {
      try {
        final again = await _getJson(payTargetUrl(named));
        if (again['tag'] == 'payRequest' &&
            again['callback'] == pay['callback']) {
          return TargetOk(named);
        }
      } catch (_) {}
    }
    return TargetOk(target);
  }

  static String? _identifier(Object? metadata) {
    try {
      final list = jsonDecode(metadata as String) as List;
      for (final e in list) {
        if (e is List && e.length == 2) {
          if (e[0] == 'text/identifier' || e[0] == 'text/email') {
            final a = normalizeLightningAddress(e[1] as String);
            if (a != null) return a;
          }
        }
      }
    } catch (_) {}
    return null;
  }

  /// An invoice for [minor] units of [currency] to [target] (from
  /// [normalizePayTarget]), or the bare target if anything on the way
  /// fails. The invoice names [groupName] in its comment (LUD-12), when
  /// the recipient's server takes one.
  Future<LightningPayment> prepare({
    required String target,
    required int minor,
    required String currency,
    String? groupName,
  }) async {
    final bare = LightningPayment.addressOnly(
      Uri.parse('lightning:${isLnurl(target) ? target.toUpperCase() : target}'),
    );
    try {
      if (!priceCurrencies.contains(currency)) return bare;
      final prices = await _getJson(_priceSource);
      final price = prices[currency];
      if (price is! num || price <= 0) return bare;
      final sats = satsFor(minor, price.toDouble());

      final pay = await _getJson(payTargetUrl(target));
      final callback = pay['callback'];
      final min = pay['minSendable'];
      final max = pay['maxSendable'];
      if (pay['tag'] != 'payRequest' || callback is! String) return bare;
      final msat = sats * 1000;
      if (min is num && msat < min) return bare;
      if (max is num && msat > max) return bare;
      final cb = Uri.parse(callback);
      if (_payUrl(cb) == null) return bare;
      final note = groupName == null
          ? null
          : groupComment(groupName, pay['commentAllowed']);
      Future<String?> invoice({String? comment}) async {
        final answer = await _getJson(
          cb.replace(
            queryParameters: {
              ...cb.queryParameters,
              'amount': '$msat',
              'comment': ?comment,
            },
          ),
        );
        final pr = answer['pr'];
        // The wallet would pay what the invoice says, so it must be exactly
        // what was asked for (LUD-06).
        return pr is String && invoiceMsat(pr) == msat ? pr : null;
      }

      String? pr;
      try {
        pr = await invoice(comment: note);
      } on HttpException {
        // An error answer, handled below like a refusal. A server that
        // cannot be reached or stalls is not asked again.
        if (note == null) rethrow;
      }
      // A server that refuses the comment is asked once more without it,
      // so the payment still gets its amount.
      if (pr == null && note != null) pr = await invoice();
      if (pr == null) return bare;
      return LightningPayment.invoice(Uri.parse('lightning:$pr'), sats);
    } catch (_) {
      return bare;
    }
  }
}

/// [comment] cut to the [allowed] length a pay request names in
/// commentAllowed (LUD-12), or null when it allows none. Cut between whole
/// characters and counted in UTF-8 bytes, which are never fewer than the
/// characters or UTF-16 units other servers count, so it fits any of them.
String? fitComment(String comment, Object? allowed) {
  final text = comment.trim();
  if (allowed is! num || allowed < 1 || text.isEmpty) return null;
  final max = allowed.toInt();
  final out = StringBuffer();
  var bytes = 0;
  for (final r in text.runes) {
    final c = String.fromCharCode(r);
    bytes += utf8.encode(c).length;
    if (bytes > max) break;
    out.write(c);
  }
  final s = out.toString().trim();
  return s.isEmpty ? null : s;
}

/// The comment for a payment in group [groupName], "Teili · " and the name,
/// or the name alone when the recipient's server allows only [allowed]
/// characters, so as much of the name as possible shows in their wallet.
String? groupComment(String groupName, Object? allowed) {
  final name = groupName.trim();
  if (name.isEmpty) return fitComment('Teili', allowed);
  final full = 'Teili · $name';
  if (allowed is num && utf8.encode(full).length <= allowed) return full;
  return fitComment(name, allowed);
}

/// The amount of a mainnet BOLT11 invoice in millisats, from its
/// human-readable part ("lnbc" + amount + multiplier). Null when it is not
/// one or has no amount.
int? invoiceMsat(String invoice) {
  final t = invoice.trim().toLowerCase();
  final sep = t.lastIndexOf('1');
  if (sep < 0) return null;
  final m = RegExp(r'^lnbc(\d+)([munp]?)$').firstMatch(t.substring(0, sep));
  if (m == null) return null;
  final n = BigInt.parse(m.group(1)!);
  // msat per unit: 1 BTC is 10^11 msat.
  final msat = switch (m.group(2)) {
    'm' => n * BigInt.from(100000000),
    'u' => n * BigInt.from(100000),
    'n' => n * BigInt.from(100),
    'p' => n % BigInt.from(10) == BigInt.zero ? n ~/ BigInt.from(10) : null,
    _ => n * BigInt.from(100000000000),
  };
  if (msat == null || msat <= BigInt.zero || !msat.isValidInt) return null;
  return msat.toInt();
}

/// GETs JSON from [uri]. The whole request, body included, must be done
/// within [timeout] and stay under 64 KiB, so a server that stalls or
/// floods cannot keep the app waiting.
Future<Map<String, Object?>> httpGetJson(
  Uri uri, {
  Duration timeout = const Duration(seconds: 15),
}) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    return await _fetchJson(client, uri).timeout(timeout);
  } finally {
    client.close(force: true);
  }
}

const _maxBody = 64 * 1024;

Future<Map<String, Object?>> _fetchJson(HttpClient client, Uri uri) async {
  final req = await client.getUrl(uri);
  final res = await req.close();
  if (res.statusCode != 200) throw HttpException('${res.statusCode}');
  final bytes = <int>[];
  await for (final chunk in res) {
    bytes.addAll(chunk);
    if (bytes.length > _maxBody) throw const HttpException('too large');
  }
  return (jsonDecode(utf8.decode(bytes)) as Map).cast();
}
