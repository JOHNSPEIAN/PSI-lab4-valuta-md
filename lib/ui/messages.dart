import '../data/rates_repository.dart';
import '../domain/amount_input.dart';
import '../domain/errors.dart';
import 'format.dart';

/// Every text the user can see about errors and data freshness.
abstract final class Messages {
  static String amount(AmountError error) => switch (error) {
    AmountError.empty => 'Введите сумму',
    AmountError.notANumber => 'Сумма должна быть числом, например 1500 или 1 500,50',
    AmountError.zero => 'Сумма должна быть больше нуля',
    AmountError.negative => 'Сумма не может быть отрицательной',
    AmountError.tooManyDecimals => 'Не больше $maxFractionDigits знаков после запятой',
    AmountError.tooLarge => 'Слишком большая сумма',
  };

  static String failure(RatesException? error) => switch (error) {
    NetworkFailure() => 'Нет связи с Национальным банком Молдовы.',
    MalformedData() => 'НБМ вернул некорректные данные.',
    NotPublished(:final date) => 'Курс на ${Fmt.date(date)} не опубликован.',
    NoRatesAvailable(:final cause) =>
      cause == null
          ? 'НБМ не публиковал курсы в последние 10 дней.'
          : '${failure(cause)} Сохранённых курсов пока нет.',
    null => 'Не удалось получить курсы.',
  };

  static String notice(RateNotice notice) => switch (notice.kind) {
    RateNoticeKind.weekend =>
      '${Fmt.date(notice.requested)} — ${Fmt.weekday(notice.requested)}: в выходные НБМ не публикует курс. '
          'Используется курс за ${Fmt.date(notice.used)}.',
    RateNoticeKind.notPublished =>
      'Курс на ${Fmt.date(notice.requested)} не опубликован (праздник). Используется курс за ${Fmt.date(notice.used)}.',
    RateNoticeKind.notYetPublished =>
      'Курс на ${Fmt.date(notice.requested)} ещё не опубликован — НБМ публикует его обычно до 13:00. '
          'Используется курс за ${Fmt.date(notice.used)}.',
  };

  static String offline(RatesSnapshot snapshot) {
    final saved = snapshot.savedAt == null ? '' : ', сохранены ${Fmt.dateTime(snapshot.savedAt!)}';
    return '${failure(snapshot.failure)} Показаны сохранённые курсы НБМ на ${Fmt.date(snapshot.day.date)}$saved.';
  }
}
