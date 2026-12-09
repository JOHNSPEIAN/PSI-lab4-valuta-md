import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../domain/amount_input.dart';
import '../theme.dart';

/// Calculator-style keypad: digits, comma, backspace (long press clears).
class Keypad extends StatelessWidget {
  const Keypad({super.key, required this.onKey, required this.onClear});

  final ValueChanged<String> onKey;
  final VoidCallback onClear;

  static const _rows = [
    ['7', '8', '9'],
    ['4', '5', '6'],
    ['1', '2', '3'],
    [Keys.comma, '0', Keys.backspace],
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final row in _rows)
          Expanded(
            child: Row(
              children: [
                for (final key in row)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: _Key(
                        label: key,
                        onTap: () => onKey(key),
                        onLongPress: key == Keys.backspace ? onClear : null,
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Key extends StatefulWidget {
  const _Key({required this.label, required this.onTap, this.onLongPress});

  final String label;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  State<_Key> createState() => _KeyState();
}

class _KeyState extends State<_Key> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final scheme = Theme.of(context).colorScheme;
    final isBack = widget.label == Keys.backspace;
    return AnimatedScale(
      scale: _down ? 0.93 : 1,
      duration: const Duration(milliseconds: 90),
      child: Material(
        color: _down ? palette.keyPressed : palette.key,
        borderRadius: BorderRadius.circular(22),
        shadowColor: Colors.black26,
        elevation: _down ? 0 : 1,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTapDown: (_) => setState(() => _down = true),
          onTapCancel: () => setState(() => _down = false),
          onTap: () {
            setState(() => _down = false);
            HapticFeedback.lightImpact();
            widget.onTap();
          },
          onLongPress: widget.onLongPress == null
              ? null
              : () {
                  setState(() => _down = false);
                  HapticFeedback.mediumImpact();
                  widget.onLongPress!();
                },
          child: Center(
            child: isBack
                ? Icon(Icons.backspace_outlined, color: scheme.primary, size: 26)
                : Text(
                    widget.label,
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w500,
                      color: widget.label == Keys.comma ? scheme.primary : null,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
