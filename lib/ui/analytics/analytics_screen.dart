import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app.dart';
import '../../domain/calendar.dart';
import '../../domain/period_stats.dart';
import '../../state/analytics_controller.dart';
import '../converter/currency_sheet.dart';
import '../format.dart';
import '../messages.dart';
import '../theme.dart';
import '../widgets/aurora.dart';
import '../widgets/common.dart';
import '../widgets/rate_chart.dart';

Color trendColor(Trend? trend) => switch (trend) {
  Trend.rise => Brand.rise,
  Trend.fall => Brand.fall,
  _ => Brand.flat,
};

IconData trendIcon(Trend? trend) => switch (trend) {
  Trend.rise => Icons.trending_up_rounded,
  Trend.fall => Icons.trending_down_rounded,
  _ => Icons.trending_flat_rounded,
};

/// "Сравнение за неделю" / "Сравнение за месяц": chart, min/max/average, change and trend.
class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key, required this.controller, required this.title});

  final AnalyticsController controller;
  final String title;

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  final _scrolled = ValueNotifier(false);

  AnalyticsController get controller => widget.controller;
  String get title => widget.title;

  @override
  void dispose() {
    _scrolled.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final stats = controller.stats;
        final series = controller.series;
        final topInset = MediaQuery.paddingOf(context).top;
        final scrim = Theme.of(context).scaffoldBackgroundColor;
        return Stack(
          children: [
            NotificationListener<ScrollNotification>(
              onNotification: (n) {
                _scrolled.value = n.metrics.pixels > 260;
                return false;
              },
              child: RefreshIndicator(
                edgeOffset: MediaQuery.paddingOf(context).top,
                onRefresh: () => controller.load(force: true),
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: _Header(controller: controller, title: title),
                    ),
                    if (stats == null)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: controller.loading || controller.rates.day == null
                            ? const Center(child: CircularProgressIndicator())
                            : EmptyState(
                                icon: Icons.query_stats_rounded,
                                title: 'Нет данных за период',
                                text: series?.offline == true
                                    ? 'Нет связи с НБМ, а сохранённых курсов за этот период нет. '
                                          'Подключитесь к интернету и обновите экран.'
                                    : Messages.failure(controller.error),
                                action: 'Повторить',
                                onAction: () => controller.load(force: true),
                              ),
                      )
                    else
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                        sliver: SliverList.list(
                          children: [
                            if (series != null && (series.offline || series.unavailableDays > 0)) ...[
                              StatusBanner(
                                tone: BannerTone.warning,
                                icon: Icons.wifi_off_rounded,
                                title: 'Часть данных недоступна',
                                text:
                                    'Нет связи с НБМ: ${Fmt.days(series.unavailableDays)} без курса. '
                                    'График построен по сохранённым данным (${Fmt.days(stats.points.length)}), '
                                    'актуальным на ${Fmt.date(stats.last.date)}.',
                                action: 'Обновить',
                                onAction: () => controller.load(force: true),
                              ),
                              const SizedBox(height: 12),
                            ],
                            if (controller.rates.isOffline && !(series?.offline ?? false)) ...[
                              StatusBanner(
                                tone: BannerTone.warning,
                                icon: Icons.wifi_off_rounded,
                                title: 'Офлайн-режим',
                                text:
                                    'Нет сети. График построен по сохранённым курсам НБМ, актуальным на ${Fmt.date(stats.last.date)}.',
                              ),
                              const SizedBox(height: 12),
                            ],
                            if (controller.base == controller.quote) ...[
                              const StatusBanner(
                                tone: BannerTone.info,
                                icon: Icons.info_outline_rounded,
                                text: 'Выбрана одна и та же валюта — курс всегда равен 1, изменений нет.',
                              ),
                              const SizedBox(height: 12),
                            ],
                            _ChartCard(controller: controller, stats: stats),
                            const SizedBox(height: 16),
                            _StatsGrid(controller: controller, stats: stats),
                            const SizedBox(height: 16),
                            _Footer(controller: controller, stats: stats),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            // Keeps the status bar readable when content scrolls under it.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: topInset,
              child: IgnorePointer(
                child: ValueListenableBuilder<bool>(
                  valueListenable: _scrolled,
                  builder: (context, scrolled, child) => AnnotatedRegion<SystemUiOverlayStyle>(
                    // light icons over the gradient header, theme-coloured icons over content
                    value: !scrolled || Theme.of(context).brightness == Brightness.dark
                        ? SystemUiOverlayStyle.light
                        : SystemUiOverlayStyle.dark,
                    child: AnimatedOpacity(
                      opacity: scrolled ? 1 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: child,
                    ),
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [scrim.withValues(alpha: 0.95), scrim.withValues(alpha: 0)],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.controller, required this.title});

  final AnalyticsController controller;
  final String title;

  @override
  Widget build(BuildContext context) {
    final stats = controller.stats;
    final series = controller.series;
    final color = trendColor(stats?.trend);
    final end = series?.to ?? controller.rates.day?.date;
    final start = end == null ? null : addDays(end, -(controller.days - 1));

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Aurora(
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(34)),
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + 10, 20, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.6,
                          ),
                        ),
                        Text(
                          start == null
                              ? 'Последние ${Fmt.days(controller.days)}'
                              : 'Последние ${Fmt.days(controller.days)} · ${Fmt.short(start)} – ${Fmt.short(end!)}',
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 13.5),
                        ),
                      ],
                    ),
                  ),
                  if (controller.loading)
                    const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              _PairSelector(controller: controller),
              const SizedBox(height: 18),
              if (stats != null) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: AnimatedValue(
                          value: stats.last.value,
                          format: Fmt.rate,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 42,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -1.2,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        controller.quote,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _TrendPill(stats: stats),
                    _GlassPill(
                      text: '${Fmt.signedRate(stats.change)}  (${Fmt.percent(stats.changePercent)})',
                      color: color,
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PairSelector extends StatelessWidget {
  const _PairSelector({required this.controller});

  final AnalyticsController controller;

  @override
  Widget build(BuildContext context) {
    final converter = controller.converter;
    final day = controller.rates.day;
    Future<void> pick(bool base) async {
      if (day == null) return;
      final code = await pickCurrency(
        context,
        day: day,
        selected: base ? converter.from : converter.to,
        title: base ? 'Какую валюту сравнивать' : 'В какой валюте выражать курс',
        favorites: AppScope.of(context).settings.favorites,
      );
      if (code == null) return;
      base ? converter.setFrom(code) : converter.setTo(code);
    }

    Widget side(String code, bool base) => Material(
      color: Colors.white.withValues(alpha: 0.16),
      shape: StadiumBorder(side: BorderSide(color: Colors.white.withValues(alpha: 0.3))),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: () => pick(base),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 6, 12, 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              FlagBadge(code, size: 30, onGradient: true),
              const SizedBox(width: 8),
              Text(
                code,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15),
              ),
              const Icon(Icons.expand_more_rounded, color: Colors.white70, size: 18),
            ],
          ),
        ),
      ),
    );

    return Row(
      children: [
        side(converter.from, true),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 8),
          child: Icon(Icons.arrow_forward_rounded, color: Colors.white70, size: 20),
        ),
        side(converter.to, false),
        const Spacer(),
        IconButton.filledTonal(
          style: IconButton.styleFrom(backgroundColor: Colors.white.withValues(alpha: 0.18)),
          tooltip: 'Обратный курс',
          onPressed: () {
            HapticFeedback.mediumImpact();
            converter.swap();
          },
          icon: const Icon(Icons.swap_horiz_rounded, color: Colors.white),
        ),
      ],
    );
  }
}

class _TrendPill extends StatelessWidget {
  const _TrendPill({required this.stats});

  final PeriodStats stats;

  @override
  Widget build(BuildContext context) {
    final color = trendColor(stats.trend);
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 10, offset: const Offset(0, 3)),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.15), shape: BoxShape.circle),
            child: Icon(trendIcon(stats.trend), size: 18, color: color),
          ),
          const SizedBox(width: 6),
          Text(
            Fmt.trend(stats.trend),
            style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 14),
          ),
        ],
      ),
    );
  }
}

class _GlassPill extends StatelessWidget {
  const _GlassPill({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(30),
      border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
    ),
    child: Text(
      text,
      style: const TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.w700,
        fontSize: 13.5,
        fontFeatures: [FontFeature.tabularFigures()],
      ),
    ),
  );
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({required this.controller, required this.stats});

  final AnalyticsController controller;
  final PeriodStats stats;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 10, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  '1 ${controller.base} в ${controller.quote}',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
                const Spacer(),
                Icon(Icons.touch_app_outlined, size: 16, color: AppPalette.of(context).muted),
                const SizedBox(width: 4),
                Text('ведите пальцем', style: TextStyle(fontSize: 12, color: AppPalette.of(context).muted)),
              ],
            ),
            const SizedBox(height: 4),
            SizedBox(
              height: 250,
              child: RateChart(points: stats.points, color: trendColor(stats.trend), average: stats.average),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.controller, required this.stats});

  final AnalyticsController controller;
  final PeriodStats stats;

  @override
  Widget build(BuildContext context) {
    final color = trendColor(stats.trend);
    final tiles = [
      _StatTile(
        icon: Icons.south_rounded,
        iconColor: Brand.fall,
        label: 'Минимум',
        value: Fmt.rate(stats.min.value),
        caption: '${Fmt.short(stats.min.date)}, ${Fmt.weekday(stats.min.date)}',
      ),
      _StatTile(
        icon: Icons.north_rounded,
        iconColor: Brand.rise,
        label: 'Максимум',
        value: Fmt.rate(stats.max.value),
        caption: '${Fmt.short(stats.max.date)}, ${Fmt.weekday(stats.max.date)}',
      ),
      _StatTile(
        icon: Icons.horizontal_rule_rounded,
        iconColor: Brand.warning,
        label: 'Среднее',
        value: Fmt.rate(stats.average),
        caption: 'точек на графике: ${stats.points.length}',
      ),
      _StatTile(
        icon: trendIcon(stats.trend),
        iconColor: color,
        label: 'Изменение',
        value: Fmt.signedRate(stats.change),
        valueColor: color,
        caption: '${Fmt.rate(stats.first.value)} → ${Fmt.rate(stats.last.value)}',
      ),
      _StatTile(
        icon: Icons.percent_rounded,
        iconColor: color,
        label: 'Изменение, %',
        value: Fmt.percent(stats.changePercent),
        valueColor: color,
        caption: Fmt.trend(stats.trend),
      ),
      _StatTile(
        icon: Icons.waves_rounded,
        iconColor: Brand.violet,
        label: 'Разброс',
        value: Fmt.percent(stats.volatilityPercent).replaceFirst('+', ''),
        caption: 'станд. отклонение от среднего',
      ),
    ];
    return GridView.count(
      crossAxisCount: 2,
      padding: EdgeInsets.zero, // otherwise the grid adds the status-bar inset on top
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.32,
      children: [
        for (var i = 0; i < tiles.length; i++)
          TweenAnimationBuilder<double>(
            key: ValueKey('${controller.base}${controller.quote}$i'),
            tween: Tween(begin: 0, end: 1),
            duration: Duration(milliseconds: 380 + i * 70),
            curve: Curves.easeOutCubic,
            builder: (context, t, child) => Opacity(
              opacity: t,
              child: Transform.translate(offset: Offset(0, 16 * (1 - t)), child: child),
            ),
            child: tiles[i],
          ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.caption,
    this.valueColor,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final String caption;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final muted = AppPalette.of(context).muted;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: iconColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, size: 16, color: iconColor),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: muted, fontWeight: FontWeight.w600, fontSize: 12.5),
                  ),
                ),
              ],
            ),
            const Spacer(),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  color: valueColor,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              caption,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: muted, fontSize: 11.5),
            ),
          ],
        ),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({required this.controller, required this.stats});

  final AnalyticsController controller;
  final PeriodStats stats;

  @override
  Widget build(BuildContext context) {
    final muted = AppPalette.of(context).muted;
    final series = controller.series!;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.verified_outlined, size: 16, color: muted),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'Официальные курсы НБМ (bnm.md). Рабочих дней в периоде: ${series.businessDays}, '
            'данные актуальны на ${Fmt.date(stats.last.date)}. В выходные и праздники НБМ курс не публикует.',
            style: TextStyle(color: muted, fontSize: 12, height: 1.4),
          ),
        ),
      ],
    );
  }
}
