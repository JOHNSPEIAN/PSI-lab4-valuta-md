/// Amount entry: keypad editing rules and validation of free text (paste from the clipboard).
library;

const maxIntegerDigits = 12;
const maxFractionDigits = 2;
const maxAmount = 999999999999.99;

enum AmountError { empty, notANumber, zero, negative, tooManyDecimals, tooLarge }

class AmountParseResult {
  const AmountParseResult.ok(double this.value) : error = null;
  const AmountParseResult.fail(AmountError this.error) : value = null;

  final double? value;
  final AmountError? error;

  bool get isValid => error == null;
}

final _number = RegExp(r'^([+-])?(\d*)(?:[.,](\d*))?$');
final _spaces = RegExp(r'[\s  ]');

/// Validates text typed or pasted by a person: `1500`, `1 500,50`, `0.5`.
AmountParseResult parseAmount(String? text) {
  final raw = (text ?? '').replaceAll(_spaces, '');
  if (raw.isEmpty) return const AmountParseResult.fail(AmountError.empty);
  final match = _number.firstMatch(raw);
  final integer = match?.group(2) ?? '';
  final fraction = match?.group(3) ?? '';
  if (match == null || (integer.isEmpty && fraction.isEmpty)) {
    return const AmountParseResult.fail(AmountError.notANumber);
  }
  final value = double.parse('${integer.isEmpty ? '0' : integer}.${fraction.isEmpty ? '0' : fraction}');
  final negative = match.group(1) == '-';
  if (value == 0) return const AmountParseResult.fail(AmountError.zero);
  if (negative) return const AmountParseResult.fail(AmountError.negative);
  if (fraction.replaceFirst(RegExp(r'0+$'), '').length > maxFractionDigits) {
    return const AmountParseResult.fail(AmountError.tooManyDecimals);
  }
  if (value > maxAmount) return const AmountParseResult.fail(AmountError.tooLarge);
  return AmountParseResult.ok(value);
}

/// Keys of the on-screen keypad.
abstract final class Keys {
  static const comma = ',';
  static const doubleZero = '00';
  static const backspace = 'back';
}

/// Applies one keypad key to the current text. Invalid keystrokes are ignored, so the keypad
/// can never produce letters, a second comma, leading zeros or too many digits.
String applyKey(String current, String key) {
  if (key == Keys.backspace) {
    return current.isEmpty ? current : current.substring(0, current.length - 1);
  }
  if (key == Keys.comma) {
    if (current.contains(Keys.comma)) return current;
    return current.isEmpty ? '0,' : '$current,';
  }
  if (!RegExp(r'^\d{1,2}$').hasMatch(key)) return current;

  var next = current;
  for (final digit in key.split('')) {
    next = _appendDigit(next, digit);
  }
  return next;
}

String _appendDigit(String current, String digit) {
  final commaAt = current.indexOf(Keys.comma);
  if (commaAt >= 0) {
    final fraction = current.substring(commaAt + 1);
    return fraction.length >= maxFractionDigits ? current : '$current$digit';
  }
  if (current == '0') return digit; // no leading zeros
  if (current.isEmpty && digit == '0') return '0';
  return current.length >= maxIntegerDigits ? current : '$current$digit';
}
