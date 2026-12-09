# Publishes lab 4: creates the GitHub repository, pushes all stage branches and merges
# one Pull Request per stage, in order, with merge commits.
# Run from the project folder:  powershell -ExecutionPolicy Bypass -File scripts\publish.ps1
$ErrorActionPreference = 'Stop'
$repo = 'PSI-lab4-valuta-md'
$gh = (Get-Command gh -ErrorAction SilentlyContinue).Source
if (-not $gh) { $gh = 'C:\Program Files\GitHub CLI\gh.exe' }
Set-Location (Split-Path $PSScriptRoot -Parent)

$stages = @(
  @{ Branch = 'setup/flutter-scaffold'; Title = 'Setup: Flutter Android scaffold, brand icon and splash';
     Body = "EN: flutter create for Android, offline dependencies, adaptive vector icon, gradient splash.`nRU: Каркас Flutter для Android, зависимости из локального кэша, векторная иконка, градиентная заставка." },
  @{ Branch = 'docs/spec'; Title = 'Spec: scenarios, requirements, data source and architecture';
     Body = "EN: docs/SPEC.md - variant B, 19 requirements, historical data decision, statistics rules, architecture.`nRU: docs/SPEC.md - вариант Б, 19 требований, выбор источника истории, правила статистики, архитектура." },
  @{ Branch = 'feature/data-layer'; Title = 'Data: domain model, BNM client, local database, repository';
     Body = "EN: Pure-Dart domain (conversion, PeriodStats, validation, calendar), BNM XML client/parser, day-by-day JSON database, repository with weekend and offline handling.`nRU: Домен на Dart, клиент и парсер XML НБМ, база курсов по дням, репозиторий с выходными и офлайном." },
  @{ Branch = 'feature/converter'; Title = 'Converter screen with gradient hero and custom keypad';
     Body = "EN: Aurora hero, flags, count-up result, swap, quick amounts, paste with validation, keypad with haptics.`nRU: Градиентная шапка, флаги, анимированный результат, обмен валют, быстрые суммы, вставка с проверкой, клавиатура с виброоткликом." },
  @{ Branch = 'feature/analytics'; Title = 'Week and month comparison screens with an interactive chart';
     Body = "EN: CustomPainter chart, min/max/average, change in units and %, trend, spread, 7-day sparkline.`nRU: Собственный график, минимум/максимум/среднее, изменение в единицах и %, тенденция, разброс, мини-график за 7 дней." },
  @{ Branch = 'feature/extras'; Title = 'Rates list, favourites, history, date picker, settings, airplane mode';
     Body = "EN: All rates with daily change, favourites, history, rate on any date, theme and cache settings, offline detection.`nRU: Все курсы с изменением за день, избранное, история, курс на дату, настройки темы и кэша, определение офлайна." },
  @{ Branch = 'test/unit-tests'; Title = 'Tests: 36 network-free unit tests';
     Body = "EN: flutter test - parsing, PeriodStats, empty data set, validation, repository, database restart.`nRU: flutter test - разбор ответа, статистика, пустой набор, проверка ввода, репозиторий, база после перезапуска." },
  @{ Branch = 'docs/report'; Title = 'Docs: README, report, AI log, screenshots';
     Body = "EN: English-first README, REPORT.md, AI log, screenshots, this publish script.`nRU: README (английский и русский), REPORT.md, журнал работы ИИ, скриншоты, скрипт публикации." }
)

& $gh auth status | Out-Null
if (-not (git remote | Select-String -Quiet '^origin$')) {
  & $gh repo create $repo --public --source . --remote origin `
    --description 'Валюта MD: Flutter/Dart Android currency converter with official NBM rates and weekly/monthly analytics (lab #4)'
}
git push -u origin main
git push -u origin ($stages | ForEach-Object { $_.Branch })

foreach ($s in $stages) {
  Write-Host "== $($s.Branch)" -ForegroundColor Cyan
  & $gh pr create --base main --head $s.Branch --title $s.Title --body $s.Body
  & $gh pr merge $s.Branch --merge
}
git switch main
git pull
git log --oneline --graph -n 30
