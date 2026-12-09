import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../state/converter_controller.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Recent conversions; tapping one repeats it.
Future<void> showHistory(BuildContext context, ConverterController converter) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.95,
      builder: (context, scroll) => ListenableBuilder(
        listenable: converter,
        builder: (context, _) {
          final history = converter.history;
          final muted = AppPalette.of(context).muted;
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 8, 8),
                child: Row(
                  children: [
                    Text('История', style: Theme.of(context).textTheme.titleLarge),
                    const Spacer(),
                    if (history.isNotEmpty)
                      TextButton.icon(
                        onPressed: () {
                          HapticFeedback.mediumImpact();
                          converter.clearHistory();
                        },
                        icon: const Icon(Icons.delete_sweep_outlined),
                        label: const Text('Очистить'),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: history.isEmpty
                    ? const EmptyState(
                        icon: Icons.history_rounded,
                        title: 'Пока пусто',
                        text: 'Здесь появятся ваши конвертации — через секунду после ввода суммы.',
                      )
                    : ListView.separated(
                        controller: scroll,
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                        itemCount: history.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, i) {
                          final e = history[i];
                          return Card(
                            clipBehavior: Clip.antiAlias,
                            child: ListTile(
                              contentPadding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                              leading: SizedBox(
                                width: 56,
                                height: 40,
                                child: Stack(
                                  children: [
                                    FlagBadge(e.from, size: 36),
                                    Positioned(right: 0, bottom: 0, child: FlagBadge(e.to, size: 28)),
                                  ],
                                ),
                              ),
                              title: Text(
                                '${Fmt.amount(e.amount)} ${e.from} → ${Fmt.amount(e.result)} ${e.to}',
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                              subtitle: Text(
                                'курс на ${Fmt.date(e.rateDate)} · ${Fmt.dateTime(e.at)}',
                                style: TextStyle(color: muted, fontSize: 12),
                              ),
                              trailing: Icon(
                                Icons.replay_rounded,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                              onTap: () {
                                HapticFeedback.selectionClick();
                                converter.repeat(e);
                                Navigator.pop(context);
                              },
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    ),
  );
}
