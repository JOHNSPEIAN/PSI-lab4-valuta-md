/// Expected failures while getting rates. Every one is shown to the user as a clear message.
sealed class RatesException implements Exception {
  const RatesException();
}

/// No connection, timeout or an HTTP error from the source.
class NetworkFailure extends RatesException {
  const NetworkFailure(this.reason);

  final String reason;

  @override
  String toString() => 'NetworkFailure($reason)';
}

/// The source has nothing for this date (weekend, holiday, not yet published).
class NotPublished extends RatesException {
  const NotPublished(this.date);

  final DateTime date;

  @override
  String toString() => 'NotPublished($date)';
}

/// The source answered with something that is not a valid rates document.
class MalformedData extends RatesException {
  const MalformedData(this.reason);

  final String reason;

  @override
  String toString() => 'MalformedData($reason)';
}

/// Nothing to show: no network and nothing saved, or nothing published in the search window.
class NoRatesAvailable extends RatesException {
  const NoRatesAvailable(this.cause);

  final RatesException? cause;

  @override
  String toString() => 'NoRatesAvailable($cause)';
}
