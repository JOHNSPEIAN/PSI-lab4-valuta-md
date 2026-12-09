import 'package:xml/xml.dart';

import '../domain/errors.dart';
import '../domain/models.dart';

final _code = RegExp(r'^[A-Z]{3}$');
final _bnmDate = RegExp(r'^(\d{2})\.(\d{2})\.(\d{4})$');

/// Parses the National Bank of Moldova XML feed:
///
/// ```xml
/// <ValCurs Date="09.12.2026" name="Обменные ставки">
///   <Valute ID="44"><NumCode>840</NumCode><CharCode>USD</CharCode>
///     <Nominal>1</Nominal><Name>Доллар США</Name><Value>18.3383</Value></Valute>
/// </ValCurs>
/// ```
///
/// Throws [NotPublished] for an empty document and [MalformedData] for anything broken.
RatesDay parseBnmXml(String body, DateTime requested) {
  if (body.trim().isEmpty) throw NotPublished(requested);

  final XmlDocument document;
  try {
    document = XmlDocument.parse(body);
  } on XmlException catch (e) {
    throw MalformedData('invalid XML: ${e.message}');
  }
  final root = document.rootElement;
  if (root.name.local != 'ValCurs') {
    throw MalformedData('unexpected root <${root.name.local}>');
  }
  final valutes = root.findElements('Valute').toList();
  if (valutes.isEmpty) throw NotPublished(requested);

  final date = _parseDate(root.getAttribute('Date'), requested);
  final rates = <ExchangeRate>[];
  for (final valute in valutes) {
    final rate = _parseValute(valute);
    if (rate.currency.code != Currency.mdl.code) rates.add(rate);
  }
  try {
    return RatesDay(date, rates);
  } on ArgumentError catch (e) {
    throw MalformedData(e.message.toString());
  }
}

DateTime _parseDate(String? text, DateTime fallback) {
  if (text == null || text.trim().isEmpty) return fallback;
  final match = _bnmDate.firstMatch(text.trim());
  if (match == null) throw MalformedData('invalid Date attribute "$text"');
  final day = int.parse(match.group(1)!);
  final month = int.parse(match.group(2)!);
  final year = int.parse(match.group(3)!);
  final date = DateTime.utc(year, month, day);
  if (date.day != day || date.month != month) throw MalformedData('impossible date "$text"');
  return date;
}

ExchangeRate _parseValute(XmlElement valute) {
  String text(String tag) {
    final value = valute.getElement(tag)?.innerText.trim() ?? '';
    if (value.isEmpty) throw MalformedData('<Valute> without <$tag>');
    return value;
  }

  final code = text('CharCode').toUpperCase();
  if (!_code.hasMatch(code)) throw MalformedData('invalid currency code "$code"');
  final nominal = int.tryParse(text('Nominal'));
  final value = double.tryParse(text('Value').replaceAll(',', '.'));
  if (nominal == null || value == null) throw MalformedData('invalid numbers for $code');
  try {
    return ExchangeRate(currency: Currency(code, text('Name')), nominal: nominal, value: value);
  } on ArgumentError catch (e) {
    throw MalformedData('invalid rate for $code: ${e.message}');
  }
}
