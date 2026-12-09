import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app.dart';
import '../../data/rates_repository.dart';
import '../../domain/models.dart';
import '../../state/analytics_controller.dart';
import '../../state/converter_controller.dart';
import '../analytics/analytics_screen.dart';
import '../home_shell.dart';
import '../settings/settings_screen.dart';
import '../format.dart';
import '../messages.dart';
import '../theme.dart';
import '../widgets/aurora.dart';
import '../widgets/common.dart';
import '../widgets/rate_chart.dart';
import 'currency_sheet.dart';
import 'history_sheet.dart';
import 'keypad.dart';

class ConverterScreen extends StatelessWidget {
  const ConverterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    return ListenableBuilder(
      listenable: services.converter,
      builder: (context, _) {
        final rates = services.rates;
        final day = rates.day;
        if (day == null) {
          return rates.error == null || rates.loading
              ? const _LoadingHero()
              : EmptyState(
                  icon: Icons.cloud_off_rounded,
                  title: 'Курсы недоступны',
                  text: Messages.failure(rates.error),
                  action: 'Повторить',
                  onAction: rates.load,
                );
        }
        final snapshot = rates.snapshot!;
        return Column(
          children: [
            _Hero(converter: services.converter, day: day, snapshot: snapshot, loading: rates.loading),
            AnimatedSize(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOutCubic,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Column(
                  children: [
                    if (snapshot.origin == DataOrigin.offline)
                      _CompactBanner(
                        color: Brand.warning,
                        icon: Icons.wifi_off_rounded,
                        text:
                            'Нет сети · курсы НБМ на ${Fmt.date(day.date)}'
                            '${snapshot.savedAt == null ? '' : ', сохранены ${Fmt.time(snapshot.savedAt!)}'}',
                        onRetry: () => rates.load(refresh: true),
                      )
                    else if (snapshot.notice != null)
                      _CompactBanner(
                        color: Theme.of(context).colorScheme.primary,
                        icon: Icons.event_busy_rounded,
                        text: Messages.notice(snapshot.notice!),
                      ),
                  ],
                ),
              ),
            ),
            if (snapshot.origin != DataOrigin.offline && snapshot.notice == null)
              _WeekSparkline(controller: services.week),
            _QuickAmounts(converter: services.converter),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: Keypad(onKey: services.converter.press, onClear: services.converter.clear),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.converter, required this.day, required this.snapshot, required this.loading});

  final ConverterController converter;
  final RatesDay day;
  final RatesSnapshot snapshot;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final conversion = converter.conversion;
    final parsed = converter.parsed;
    final from = day.currency(converter.from) ?? Currency.mdl;
    final to = day.currency(converter.to) ?? Currency.mdl;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Aurora(
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(34)),
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + 6, 8, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Text(
                    'Валюта MD',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const Spacer(),
                  if (loading)
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      ),
                    ),
                  ..._actions(context),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  InfoChip(
                    icon: Icons.calendar_today_rounded,
                    label: 'НБМ · ${Fmt.date(day.date)}',
                    onTap: () => _onDateTap(context),
                  ),
                  _SourceChip(snapshot: snapshot),
                  if (!converter.rates.isToday)
                    InfoChip(
                      icon: Icons.restart_alt_rounded,
                      label: 'Сегодня',
                      onTap: () => converter.rates.selectDate(null),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              _CurrencyLine(
                code: from.code,
                name: from.name,
                onPick: () => _pick(context, from: true),
                value: GestureDetector(
                  onLongPress: () => _paste(context),
                  child: _AmountText(text: converter.amountText),
                ),
              ),
              if (!parsed.isValid)
                Padding(
                  padding: const EdgeInsets.only(right: 12, top: 2),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: _HintPill(text: Messages.amount(parsed.error!)),
                  ),
                ),
              _SwapDivider(onSwap: converter.swap),
              _CurrencyLine(
                code: to.code,
                name: to.name,
                onPick: () => _pick(context, from: false),
                value: GestureDetector(
                  onTap: conversion == null
                      ? null
                      : () => _copy(context, '${Fmt.amount(conversion.result)} ${to.code}'),
                  child: conversion == null
                      ? const Text('—', style: _bigWhite)
                      : AnimatedValue(value: conversion.result, format: Fmt.amount, style: _bigWhite),
                ),
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Text(
                  conversion == null
                      ? 'Курс: 1 ${from.code} = ${Fmt.rate(day.pairRate(from.code, to.code)!)} ${to.code}'
                      : '1 ${from.code} = ${Fmt.rate(conversion.rate)} ${to.code}   ·   '
                            '1 ${to.code} = ${Fmt.rate(conversion.inverseRate)} ${from.code}',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _actions(BuildContext context) => [
    IconButton(
      tooltip: 'История',
      onPressed: () => showHistory(context, converter),
      icon: const Icon(Icons.history_rounded, color: Colors.white),
    ),
    IconButton(
      tooltip: 'Настройки',
      onPressed: () => Navigator.of(context).push(
        PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => const SettingsScreen(),
          transitionsBuilder: (_, animation, _, child) => FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween(
                begin: const Offset(0.06, 0),
                end: Offset.zero,
              ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
              child: child,
            ),
          ),
        ),
      ),
      icon: const Icon(Icons.tune_rounded, color: Colors.white),
    ),
  ];

  /// Rates on another date: a calendar from 2000 to tomorrow.
  Future<void> _onDateTap(BuildContext context) async {
    final rates = converter.rates;
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: rates.selectedDate ?? now,
      firstDate: DateTime(2000),
      lastDate: now.add(const Duration(days: 1)),
      helpText: 'Курс НБМ на дату',
      confirmText: 'Показать',
      cancelText: 'Отмена',
    );
    if (picked == null) return;
    HapticFeedback.selectionClick();
    final isToday = picked.year == now.year && picked.month == now.month && picked.day == now.day;
    await rates.selectDate(isToday ? null : picked);
  }

  Future<void> _pick(BuildContext context, {required bool from}) async {
    final code = await pickCurrency(
      context,
      day: day,
      selected: from ? converter.from : converter.to,
      title: from ? 'Из какой валюты' : 'В какую валюту',
      favorites: AppScope.of(context).settings.favorites,
    );
    if (code == null) return;
    from ? converter.setFrom(code) : converter.setTo(code);
  }

  Future<void> _paste(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final error = converter.paste(data?.text ?? '');
    HapticFeedback.mediumImpact();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          error == null
              ? 'Сумма вставлена из буфера обмена'
              : 'Не удалось вставить: ${Messages.amount(error)}',
        ),
      ),
    );
  }

  void _copy(BuildContext context, String text) {
    Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.selectionClick();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Скопировано: $text')));
  }
}

const _bigWhite = TextStyle(
  color: Colors.white,
  fontSize: 40,
  fontWeight: FontWeight.w700,
  letterSpacing: -1.2,
  fontFeatures: [FontFeature.tabularFigures()],
);

class _CurrencyLine extends StatelessWidget {
  const _CurrencyLine({required this.code, required this.name, required this.onPick, required this.value});

  final String code;
  final String name;
  final VoidCallback onPick;
  final Widget value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onPick,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
              child: Row(
                children: [
                  FlagBadge(code, size: 44, onGradient: true),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            code,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const Icon(Icons.expand_more_rounded, color: Colors.white70, size: 20),
                        ],
                      ),
                      SizedBox(
                        width: 110,
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: value),
          ),
        ),
      ],
    );
  }
}

/// The typed amount with digit grouping and a blinking caret.
class _AmountText extends StatefulWidget {
  const _AmountText({required this.text});

  final String text;

  @override
  State<_AmountText> createState() => _AmountTextState();
}

class _AmountTextState extends State<_AmountText> with SingleTickerProviderStateMixin {
  late final AnimationController _blink = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _blink.dispose();
    super.dispose();
  }

  static String grouped(String text) {
    if (text.isEmpty) return '0';
    final comma = text.indexOf(',');
    final integer = comma < 0 ? text : text.substring(0, comma);
    final rest = comma < 0 ? '' : text.substring(comma);
    final buffer = StringBuffer();
    for (var i = 0; i < integer.length; i++) {
      if (i > 0 && (integer.length - i) % 3 == 0) buffer.write(' ');
      buffer.write(integer[i]);
    }
    return '$buffer$rest';
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          grouped(widget.text),
          style: _bigWhite.copyWith(color: widget.text.isEmpty ? Colors.white54 : Colors.white),
        ),
        FadeTransition(
          opacity: _blink,
          child: Container(
            width: 3,
            height: 38,
            margin: const EdgeInsets.only(left: 3),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(2)),
          ),
        ),
      ],
    );
  }
}

class _SwapDivider extends StatefulWidget {
  const _SwapDivider({required this.onSwap});

  final VoidCallback onSwap;

  @override
  State<_SwapDivider> createState() => _SwapDividerState();
}

class _SwapDividerState extends State<_SwapDivider> {
  double _turns = 0;

  @override
  Widget build(BuildContext context) {
    final line = Expanded(child: Container(height: 1, color: Colors.white.withValues(alpha: 0.25)));
    return Padding(
      padding: const EdgeInsets.only(right: 12, top: 4, bottom: 4),
      child: Row(
        children: [
          line,
          const SizedBox(width: 12),
          AnimatedRotation(
            turns: _turns,
            duration: const Duration(milliseconds: 450),
            curve: Curves.easeOutBack,
            child: Material(
              color: Colors.white,
              shape: const CircleBorder(),
              elevation: 6,
              shadowColor: Brand.night.withValues(alpha: 0.5),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () {
                  HapticFeedback.mediumImpact();
                  setState(() => _turns += 0.5);
                  widget.onSwap();
                },
                child: const Padding(
                  padding: EdgeInsets.all(10),
                  child: Icon(Icons.swap_vert_rounded, color: Brand.violet, size: 26),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          line,
        ],
      ),
    );
  }
}

class _SourceChip extends StatelessWidget {
  const _SourceChip({required this.snapshot});

  final RatesSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final saved = snapshot.savedAt;
    return switch (snapshot.origin) {
      DataOrigin.network => const InfoChip(icon: Icons.cloud_done, label: 'Онлайн', dotColor: Brand.rise),
      DataOrigin.storage => InfoChip(
        icon: Icons.save_alt,
        label: saved == null ? 'Сохранено' : 'Сохранено ${Fmt.time(saved)}',
        dotColor: Brand.rise,
      ),
      DataOrigin.offline => const InfoChip(icon: Icons.wifi_off, label: 'Офлайн', dotColor: Brand.warning),
    };
  }
}

class _HintPill extends StatelessWidget {
  const _HintPill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: Colors.black.withValues(alpha: 0.22),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.info_outline_rounded, color: Colors.white, size: 14),
        const SizedBox(width: 6),
        Text(
          text,
          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );
}

class _QuickAmounts extends StatelessWidget {
  const _QuickAmounts({required this.converter});

  final ConverterController converter;

  static const _values = [10.0, 100.0, 1000.0, 5000.0];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 56,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
        children: [
          for (final v in _values)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ActionChip(
                label: Text(Fmt.typed(v)),
                labelStyle: TextStyle(fontWeight: FontWeight.w700, color: scheme.primary),
                shape: const StadiumBorder(),
                side: BorderSide(color: scheme.primary.withValues(alpha: 0.3)),
                onPressed: () {
                  HapticFeedback.selectionClick();
                  converter.setAmount(v);
                },
              ),
            ),
          ActionChip(
            avatar: Icon(Icons.content_paste_rounded, size: 18, color: scheme.primary),
            label: const Text('Вставить'),
            shape: const StadiumBorder(),
            side: BorderSide(color: scheme.primary.withValues(alpha: 0.3)),
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final data = await Clipboard.getData(Clipboard.kTextPlain);
              final error = converter.paste(data?.text ?? '');
              messenger.showSnackBar(
                SnackBar(
                  content: Text(
                    error == null ? 'Сумма вставлена' : 'Не удалось вставить: ${Messages.amount(error)}',
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _LoadingHero extends StatelessWidget {
  const _LoadingHero();

  @override
  Widget build(BuildContext context) {
    return Aurora(
      child: SizedBox.expand(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(
              width: 44,
              height: 44,
              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3),
            ),
            const SizedBox(height: 20),
            Text(
              'Загружаем курсы НБМ…',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.9),
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 7-day mini chart of the current pair; tapping opens the "Неделя" tab.
class _WeekSparkline extends StatelessWidget {
  const _WeekSparkline({required this.controller});

  final AnalyticsController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final stats = controller.stats;
        final color = trendColor(stats?.trend);
        final muted = AppPalette.of(context).muted;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => HomeShell.of(context).go(1),
              child: SizedBox(
                height: 86,
                child: Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '7 дней · ${controller.base}/${controller.quote}',
                            style: TextStyle(color: muted, fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 4),
                          if (stats == null)
                            Text(
                              controller.loading ? 'Загрузка…' : 'Нет данных',
                              style: TextStyle(color: muted),
                            )
                          else
                            Row(
                              children: [
                                Icon(trendIcon(stats.trend), color: color, size: 20),
                                const SizedBox(width: 4),
                                Text(
                                  Fmt.percent(stats.changePercent),
                                  style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 17),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(8, 12, 4, 12),
                        child: stats == null
                            ? const SizedBox.shrink()
                            : RateChart(points: stats.points, color: color, compact: true),
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: muted),
                    const SizedBox(width: 8),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// One-line status strip that leaves room for the keypad.
class _CompactBanner extends StatelessWidget {
  const _CompactBanner({required this.color, required this.icon, required this.text, this.onRetry});

  final Color color;
  final IconData icon;
  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.fromLTRB(12, 6, onRetry == null ? 12 : 0, 6),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: color.withValues(alpha: 0.35)),
    ),
    child: Row(
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13),
          ),
        ),
        if (onRetry != null)
          IconButton(
            tooltip: 'Повторить',
            onPressed: onRetry,
            icon: Icon(Icons.refresh_rounded, color: color),
          ),
      ],
    ),
  );
}
