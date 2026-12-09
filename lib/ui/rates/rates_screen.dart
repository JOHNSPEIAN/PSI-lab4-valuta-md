import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app.dart';
import '../../domain/models.dart';
import '../format.dart';
import '../home_shell.dart';
import '../theme.dart';
import '../widgets/aurora.dart';
import '../widgets/common.dart';

/// All official rates of the day with the change since the previous publication.
class RatesScreen extends StatefulWidget {
  const RatesScreen({super.key});

  @override
  State<RatesScreen> createState() => _RatesScreenState();
}

class _RatesScreenState extends State<RatesScreen> {
  String _query = '';
  late Set<String> _favorites = AppScope.of(context).settings.favorites;

  Future<void> _toggleFavorite(String code) async {
    HapticFeedback.selectionClick();
    setState(() {
      _favorites = {..._favorites};
      _favorites.contains(code) ? _favorites.remove(code) : _favorites.add(code);
    });
    await AppScope.of(context).settings.setFavorites(_favorites);
  }

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    return ListenableBuilder(
      listenable: services.rates,
      builder: (context, _) {
        final rates = services.rates;
        final day = rates.day;
        if (day == null) {
          return rates.loading
              ? const Center(child: CircularProgressIndicator())
              : EmptyState(
                  icon: Icons.cloud_off_rounded,
                  title: 'Курсы недоступны',
                  text: 'Нет связи с НБМ и нет сохранённых курсов.',
                  action: 'Повторить',
                  onAction: rates.load,
                );
        }
        final q = _query.trim().toLowerCase();
        final list =
            day.rates
                .where(
                  (r) =>
                      q.isEmpty ||
                      r.currency.code.toLowerCase().contains(q) ||
                      r.currency.name.toLowerCase().contains(q),
                )
                .toList()
              ..sort((a, b) => a.currency.code.compareTo(b.currency.code));
        final favorites = list.where((r) => _favorites.contains(r.currency.code)).toList();
        final others = list.where((r) => !_favorites.contains(r.currency.code)).toList();

        return RefreshIndicator(
          edgeOffset: MediaQuery.paddingOf(context).top,
          onRefresh: () => rates.load(refresh: true),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: _Header(day: day, onQuery: (v) => setState(() => _query = v)),
              ),
              if (list.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: EmptyState(
                    icon: Icons.search_off_rounded,
                    title: 'Ничего не найдено',
                    text: 'Попробуйте код валюты, например EUR.',
                  ),
                ),
              if (favorites.isNotEmpty) ...[
                const _SectionTitle('Избранное'),
                _rateList(favorites, rates.previous),
              ],
              if (others.isNotEmpty) ...[
                _SectionTitle(favorites.isEmpty ? 'Все валюты' : 'Остальные валюты'),
                _rateList(others, rates.previous),
              ],
              const SliverToBoxAdapter(child: SizedBox(height: 16)),
            ],
          ),
        );
      },
    );
  }

  Widget _rateList(List<ExchangeRate> items, RatesDay? previous) => SliverPadding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    sliver: SliverList.separated(
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, i) => _RateTile(
        rate: items[i],
        previous: previous?.rate(items[i].currency.code),
        favorite: _favorites.contains(items[i].currency.code),
        onFavorite: () => _toggleFavorite(items[i].currency.code),
      ),
    ),
  );
}

class _Header extends StatelessWidget {
  const _Header({required this.day, required this.onQuery});

  final RatesDay day;
  final ValueChanged<String> onQuery;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Aurora(
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(34)),
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + 10, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Курсы НБМ',
                style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800),
              ),
              Text(
                '${day.rates.length} валют к молдавскому лею · ${Fmt.date(day.date)}',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 13.5),
              ),
              const SizedBox(height: 16),
              TextField(
                onChanged: onQuery,
                style: const TextStyle(color: Colors.white),
                cursorColor: Colors.white,
                decoration: InputDecoration(
                  hintText: 'Поиск: доллар, RON, злотый…',
                  hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.7)),
                  prefixIcon: const Icon(Icons.search_rounded, color: Colors.white),
                  filled: true,
                  fillColor: Colors.white.withValues(alpha: 0.16),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => SliverToBoxAdapter(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          fontSize: 12,
          letterSpacing: 1.1,
          fontWeight: FontWeight.w700,
          color: AppPalette.of(context).muted,
        ),
      ),
    ),
  );
}

class _RateTile extends StatelessWidget {
  const _RateTile({
    required this.rate,
    required this.previous,
    required this.favorite,
    required this.onFavorite,
  });

  final ExchangeRate rate;
  final ExchangeRate? previous;
  final bool favorite;
  final VoidCallback onFavorite;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final prev = previous?.perUnit;
    final change = prev == null || prev == 0 ? null : (rate.perUnit - prev) / prev * 100;
    final color = change == null || change.abs() < 0.005
        ? Brand.flat
        : change > 0
        ? Brand.rise
        : Brand.fall;
    final code = rate.currency.code;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          final services = AppScope.of(context);
          services.converter.setPair(code, code == 'MDL' ? 'USD' : 'MDL');
          HomeShell.of(context).go(1);
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
          child: Row(
            children: [
              FlagBadge(code, size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      rate.nominal == 1 ? code : '$code × ${rate.nominal}',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                    ),
                    Text(
                      rate.currency.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: palette.muted, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${Fmt.rate(rate.value)} L',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 2),
                  if (change != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${change > 0.005
                            ? '▲'
                            : change < -0.005
                            ? '▼'
                            : '•'} ${Fmt.percent(change)}',
                        style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12),
                      ),
                    ),
                ],
              ),
              IconButton(
                tooltip: favorite ? 'Убрать из избранного' : 'В избранное',
                onPressed: onFavorite,
                icon: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
                  child: Icon(
                    favorite ? Icons.star_rounded : Icons.star_outline_rounded,
                    key: ValueKey(favorite),
                    color: favorite ? Brand.warning : palette.muted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
