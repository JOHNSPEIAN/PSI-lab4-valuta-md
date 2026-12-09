import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../domain/errors.dart';
import '../domain/models.dart';
import 'bnm_parser.dart';

/// Anything that can provide the official rates for one day (the BNM feed, or a fake in tests).
abstract interface class RatesSource {
  Future<RatesDay> fetchDay(DateTime day);
}

/// National Bank of Moldova XML feed. Unpublished dates (future, holidays, tomorrow before
/// ~13:00 Chisinau time) are answered with `404` and an empty body.
class BnmApi implements RatesSource {
  BnmApi({http.Client? client, Uri? baseUri, this.timeout = const Duration(seconds: 8)})
    : _client = client ?? http.Client(),
      _base = baseUri ?? defaultBase;

  static final defaultBase = Uri.parse('https://www.bnm.md/ru/official_exchange_rates');

  final http.Client _client;
  final Uri _base;
  final Duration timeout;

  Uri uriFor(DateTime day) {
    String two(int v) => v.toString().padLeft(2, '0');
    return _base.replace(
      queryParameters: {'get_xml': '1', 'date': '${two(day.day)}.${two(day.month)}.${day.year}'},
    );
  }

  @override
  Future<RatesDay> fetchDay(DateTime day) async {
    final http.Response response;
    try {
      response = await _client
          .get(
            uriFor(day),
            headers: const {
              'Accept': 'application/xml, text/xml;q=0.9, */*;q=0.1',
              'User-Agent': 'ValutaMD/1.0 (Android)',
            },
          )
          .timeout(timeout);
    } on TimeoutException {
      throw const NetworkFailure('timeout');
    } on SocketException catch (e) {
      throw NetworkFailure(e.message);
    } on HandshakeException catch (e) {
      throw NetworkFailure(e.message);
    } on http.ClientException catch (e) {
      throw NetworkFailure(e.message);
    }
    if (response.statusCode == HttpStatus.notFound) throw NotPublished(day);
    if (response.statusCode >= 400) throw NetworkFailure('HTTP ${response.statusCode}');
    return parseBnmXml(utf8.decode(response.bodyBytes, allowMalformed: true), day);
  }
}
