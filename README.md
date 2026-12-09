# Валюта MD · NBM currency converter for Android

**English** · [Русский](#русский)

An Android currency converter written in **Flutter / Dart** with the official exchange rates of the
**National Bank of Moldova** and two analytics screens: **week** and **month** comparison with an
interactive chart, minimum, maximum, average, change in units and percent and an explicit trend.
Lab work #4 (variant B: the lab 3 converter moved to mobile and extended). The language changed
from Python (lab 3) to Dart; no lab 3 code was reused.

| Converter | Week | Month | Chart tooltip |
|---|---|---|---|
| ![](docs/screenshots/01-converter.jpg) | ![](docs/screenshots/02-week.jpg) | ![](docs/screenshots/03-month.jpg) | ![](docs/screenshots/04-chart-tooltip.jpg) |

| Rates | Date picker | Airplane mode | Month offline |
|---|---|---|---|
| ![](docs/screenshots/05-rates.jpg) | ![](docs/screenshots/06-date-picker.jpg) | ![](docs/screenshots/07-airplane-mode.jpg) | ![](docs/screenshots/08-month-offline.jpg) |

## Features

- **Converter** — gradient "aurora" hero, flags, calculator keypad with haptics, count-up result,
  rotating swap, quick amounts, paste with validation, tap-to-copy, rate on any date since 2000.
- **Week / Month** — hand-drawn `CustomPainter` chart (reveal animation, gradient fill, average line,
  min/max markers, finger-following tooltip), min/max with dates, average, absolute and % change,
  trend (Рост / Падение / Без изменений), spread; pair selector, pull to refresh.
- **Rates** — all 40 official rates with daily change ▲/▼, search, favourites.
- **Offline** — every downloaded day is stored on the device; in airplane mode the app shows
  "Офлайн" with the date of the data and keeps converting and charting from the database.
- History of conversions, light / dark / auto theme, adaptive vector icon and splash.

## Run

Requirements: Flutter 3.47+ (Dart 3.13), Android SDK, an emulator or a phone with USB debugging.

```bash
flutter pub get
flutter run
```

The project folder name is Cyrillic; `android/gradle.properties` sets `android.overridePathCheck=true`
for that. Release APK: `flutter build apk --release`.

## Tests

One command, no network (36 tests):

```bash
flutter test
```

`test/domain_test.dart` — period statistics (min, max, average, % change, trend, empty data set),
conversion, amount validation, keypad rules, business days. `test/data_test.dart` — BNM XML parsing
(recorded answer + broken answers), repository (weekend, offline fallback, series), local database
after a restart.

## Architecture

```text
lib/domain   pure Dart: models, conversion, PeriodStats, amount input, calendar, errors
lib/data     BNM HTTP client, XML parser, day-by-day JSON database, repository, settings
lib/state    ChangeNotifier controllers: rates, converter, analytics (7 / 30 days)
lib/ui       screens (converter, analytics, rates, settings), chart, theme, widgets
```

Historical data: one request per business day to the BNM XML feed (6 in parallel), every day saved
locally forever — the month chart works right after installation and offline afterwards.
Details: [docs/SPEC.md](docs/SPEC.md), report: [REPORT.md](REPORT.md).

---

## Русский

Мобильный конвертер валют для Android на **Flutter / Dart** с официальными курсами
**Национального банка Молдовы** и экранами сравнения за **неделю** и **месяц**: интерактивный
график, минимум, максимум, среднее, изменение в единицах и процентах, явная тенденция.
Лабораторная работа №4, вариант Б. Язык сменён с Python (Лаб 3) на Dart, код Лаб 3 не использовался.

### Запуск

```bash
flutter pub get
flutter run
```

Нужны Flutter 3.47+, Android SDK и эмулятор (или телефон с отладкой по USB).

### Тесты (одной командой, без сети)

```bash
flutter test
```

### Как показать работу без сети

Включите режим полёта и перезапустите приложение (или вернитесь в него): на конвертере появится
плашка «Офлайн» и строка «Нет сети · курсы НБМ на ДД.ММ.ГГГГ, сохранены ЧЧ:ММ», конвертация,
«Неделя» и «Месяц» работают по сохранённым данным. Выключите режим полёта и нажмите ⟳ — данные обновятся.

Подробности: [docs/SPEC.md](docs/SPEC.md) · отчёт: [REPORT.md](REPORT.md) ·
журнал работы ИИ: [docs/agent-log.md](docs/agent-log.md).
