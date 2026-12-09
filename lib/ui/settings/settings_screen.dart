import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets/aurora.dart';

/// Theme, local data and information about the source.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final store = services.repository.store;
    final muted = AppPalette.of(context).muted;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: AnnotatedRegion<SystemUiOverlayStyle>(
              value: SystemUiOverlayStyle.light,
              child: Aurora(
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(34)),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(8, MediaQuery.paddingOf(context).top + 4, 20, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                      ),
                      const Padding(
                        padding: EdgeInsets.only(left: 12),
                        child: Text(
                          'Настройки',
                          style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverList.list(
              children: [
                const _Title('Оформление'),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: ValueListenableBuilder<ThemeMode>(
                      valueListenable: services.themeMode,
                      builder: (context, mode, _) => SegmentedButton<ThemeMode>(
                        segments: const [
                          ButtonSegment(value: ThemeMode.system, label: Text('Авто')),
                          ButtonSegment(value: ThemeMode.light, label: Text('Светлая')),
                          ButtonSegment(value: ThemeMode.dark, label: Text('Тёмная')),
                        ],
                        selected: {mode},
                        showSelectedIcon: false,
                        onSelectionChanged: (s) {
                          HapticFeedback.selectionClick();
                          services.setThemeMode(s.first);
                        },
                      ),
                    ),
                  ),
                ),
                const _Title('Данные на устройстве'),
                Card(
                  child: StatefulBuilder(
                    builder: (context, setState) {
                      final updated = store.lastUpdated;
                      return Column(
                        children: [
                          ListTile(
                            leading: const Icon(Icons.storage_rounded),
                            title: Text('Сохранено дней с курсами: ${store.dayCount}'),
                            subtitle: Text(
                              updated == null
                                  ? 'Пока ничего не сохранено'
                                  : 'Последнее обновление ${Fmt.dateTime(updated)}',
                            ),
                          ),
                          const Divider(height: 1, indent: 16, endIndent: 16),
                          ListTile(
                            leading: const Icon(Icons.sync_rounded),
                            title: const Text('Обновить курсы сейчас'),
                            onTap: () async {
                              final messenger = ScaffoldMessenger.of(context);
                              await services.rates.load(refresh: true);
                              setState(() {});
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text(
                                    services.rates.isOffline
                                        ? 'Нет связи с НБМ — данные не обновлены'
                                        : 'Курсы обновлены',
                                  ),
                                ),
                              );
                            },
                          ),
                          const Divider(height: 1, indent: 16, endIndent: 16),
                          ListTile(
                            leading: const Icon(Icons.delete_outline_rounded, color: Brand.fall),
                            title: const Text(
                              'Очистить сохранённые курсы',
                              style: TextStyle(color: Brand.fall),
                            ),
                            subtitle: const Text('Без сети приложению будет нечего показать'),
                            onTap: () async {
                              final ok = await showDialog<bool>(
                                context: context,
                                builder: (context) => AlertDialog(
                                  title: const Text('Очистить кэш?'),
                                  content: const Text(
                                    'Все сохранённые курсы будут удалены. Онлайн они загрузятся заново.',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(context, false),
                                      child: const Text('Отмена'),
                                    ),
                                    FilledButton(
                                      onPressed: () => Navigator.pop(context, true),
                                      child: const Text('Очистить'),
                                    ),
                                  ],
                                ),
                              );
                              if (ok != true) return;
                              await store.clear();
                              setState(() {});
                            },
                          ),
                        ],
                      );
                    },
                  ),
                ),
                const _Title('О приложении'),
                Card(
                  child: Column(
                    children: [
                      const ListTile(
                        leading: Icon(Icons.account_balance_rounded),
                        title: Text('Источник: Национальный банк Молдовы'),
                        subtitle: Text(
                          'Официальные курсы, bnm.md. Публикуются в рабочие дни, обычно до 13:00.',
                        ),
                      ),
                      const Divider(height: 1, indent: 16, endIndent: 16),
                      const ListTile(
                        leading: Icon(Icons.flutter_dash_rounded),
                        title: Text('Валюта MD 1.0.0'),
                        subtitle: Text('Flutter · Dart · лабораторная работа №4'),
                      ),
                      const Divider(height: 1, indent: 16, endIndent: 16),
                      ListTile(
                        leading: const Icon(Icons.gesture_rounded),
                        title: const Text('Подсказки'),
                        subtitle: Text(
                          'Долгое нажатие на сумму — вставить из буфера. Нажатие на результат — скопировать. '
                          'Долгое нажатие ⌫ — очистить. На графике ведите пальцем.',
                          style: TextStyle(color: muted),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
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
