import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../domain/models.dart';
import '../currency_meta.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Bottom sheet with search: popular and favourite currencies first, then all.
Future<String?> pickCurrency(
  BuildContext context, {
  required RatesDay day,
  required String selected,
  required String title,
  Set<String> favorites = const {},
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _CurrencySheet(day: day, selected: selected, title: title, favorites: favorites),
  );
}

class _CurrencySheet extends StatefulWidget {
  const _CurrencySheet({
    required this.day,
    required this.selected,
    required this.title,
    required this.favorites,
  });

  final RatesDay day;
  final String selected;
  final String title;
  final Set<String> favorites;

  @override
  State<_CurrencySheet> createState() => _CurrencySheetState();
}

class _CurrencySheetState extends State<_CurrencySheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final all = widget.day.currencies;
    final q = _query.trim().toLowerCase();
    final matches = all
        .where((c) => q.isEmpty || c.code.toLowerCase().contains(q) || c.name.toLowerCase().contains(q))
        .toList();
    final top = q.isEmpty
        ? [
            ...popularCodes,
            ...widget.favorites.where((c) => !popularCodes.contains(c)),
          ].map((code) => matches.where((c) => c.code == code).firstOrNull).whereType<Currency>().toList()
        : <Currency>[];
    final rest = matches.where((c) => !top.contains(c)).toList();

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (context, scroll) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.title, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 12),
                TextField(
                  autofocus: false,
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    hintText: 'Код или название: eur, лей…',
                    prefixIcon: const Icon(Icons.search),
                    filled: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: matches.isEmpty
                ? const EmptyState(
                    icon: Icons.search_off,
                    title: 'Ничего не найдено',
                    text: 'Попробуйте код валюты, например USD.',
                  )
                : ListView(
                    controller: scroll,
                    padding: const EdgeInsets.only(bottom: 24),
                    children: [
                      if (top.isNotEmpty) const _Header('Популярные и избранные'),
                      ...top.map(_tile),
                      if (top.isNotEmpty && rest.isNotEmpty) const _Header('Все валюты'),
                      ...rest.map(_tile),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _tile(Currency currency) {
    final selected = currency.code == widget.selected;
    final scheme = Theme.of(context).colorScheme;
    final perUnit = widget.day.perUnit(currency.code)!;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
      leading: FlagBadge(currency.code, size: 42),
      title: Row(
        children: [
          Text(currency.code, style: const TextStyle(fontWeight: FontWeight.w700)),
          if (widget.favorites.contains(currency.code)) ...[
            const SizedBox(width: 6),
            const Icon(Icons.star_rounded, size: 16, color: Brand.warning),
          ],
        ],
      ),
      subtitle: Text(currency.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: selected
          ? Icon(Icons.check_circle_rounded, color: scheme.primary)
          : Text(
              currency.code == 'MDL' ? 'база' : '${Fmt.rate(perUnit)} L',
              style: TextStyle(
                color: AppPalette.of(context).muted,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
      selected: selected,
      selectedTileColor: scheme.primary.withValues(alpha: 0.08),
      onTap: () {
        HapticFeedback.selectionClick();
        Navigator.pop(context, currency.code);
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
    child: Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 12,
        letterSpacing: 1.1,
        fontWeight: FontWeight.w700,
        color: AppPalette.of(context).muted,
      ),
    ),
  );
}
