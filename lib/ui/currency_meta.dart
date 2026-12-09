/// Visual identity of currencies: emoji flags and symbols.
library;

const _special = {'EUR': 'EU', 'XDR': null, 'XAU': null};

/// Flag emoji from the first two letters of the ISO code (USD → US → 🇺🇸), 🇪🇺 for EUR,
/// a globe for supranational units such as XDR.
String flagOf(String code) {
  final country = _special.containsKey(code) ? _special[code] : code.substring(0, 2);
  if (country == null) return '🌐';
  const base = 0x1F1E6;
  return String.fromCharCodes(country.toUpperCase().codeUnits.map((c) => base + c - 0x41));
}

const _symbols = {
  'MDL': 'L',
  'USD': r'$',
  'EUR': '€',
  'GBP': '£',
  'RUB': '₽',
  'UAH': '₴',
  'RON': 'lei',
  'JPY': '¥',
  'CNY': '¥',
  'CHF': 'Fr',
  'TRY': '₺',
  'PLN': 'zł',
  'KZT': '₸',
  'GEL': '₾',
  'ILS': '₪',
  'INR': '₹',
  'KRW': '₩',
  'AZN': '₼',
  'AMD': '֏',
  'BYN': 'Br',
  'CZK': 'Kč',
  'HUF': 'Ft',
  'BGN': 'лв',
  'SEK': 'kr',
  'NOK': 'kr',
  'DKK': 'kr',
  'CAD': r'C$',
  'AUD': r'A$',
};

String symbolOf(String code) => _symbols[code] ?? code;

/// Shown first in pickers.
const popularCodes = ['MDL', 'EUR', 'USD', 'RON', 'UAH', 'RUB', 'GBP'];
