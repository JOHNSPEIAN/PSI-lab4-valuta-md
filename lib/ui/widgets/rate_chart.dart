import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../domain/models.dart';
import '../format.dart';
import '../theme.dart';

/// Interactive line chart of a currency pair.
///
/// Draws itself from left to right, fills the area with a gradient, marks the minimum and the
/// maximum, shows the average as a dashed line, and follows the finger with a tooltip.
/// [compact] turns it into a sparkline without labels or interaction.
class RateChart extends StatefulWidget {
  const RateChart({super.key, required this.points, required this.color, this.average, this.compact = false});

  final List<RatePoint> points;
  final Color color;
  final double? average;
  final bool compact;

  @override
  State<RateChart> createState() => _RateChartState();
}

class _RateChartState extends State<RateChart> with SingleTickerProviderStateMixin {
  late final AnimationController _draw = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..forward();
  int? _selected;

  @override
  void didUpdateWidget(RateChart old) {
    super.didUpdateWidget(old);
    if (!_samePoints(old.points, widget.points)) {
      _selected = null;
      _draw.forward(from: 0);
    }
  }

  static bool _samePoints(List<RatePoint> a, List<RatePoint> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].date != b[i].date || a[i].value != b[i].value) return false;
    }
    return true;
  }

  @override
  void dispose() {
    _draw.dispose();
    super.dispose();
  }

  void _select(Offset position, Size size) {
    final layout = _ChartLayout(size, widget.points, compact: widget.compact);
    final index = layout.nearestIndex(position.dx);
    if (index != _selected) {
      HapticFeedback.selectionClick();
      setState(() => _selected = index);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        final painter = AnimatedBuilder(
          animation: _draw,
          builder: (context, _) => CustomPaint(
            size: size,
            painter: _ChartPainter(
              points: widget.points,
              color: widget.color,
              average: widget.average,
              compact: widget.compact,
              progress: Curves.easeOutCubic.transform(_draw.value),
              selected: _selected,
              gridColor: palette.chartGrid,
              labelColor: palette.muted,
              tooltipColor: theme.colorScheme.inverseSurface,
              tooltipText: theme.colorScheme.onInverseSurface,
              background: theme.cardTheme.color ?? theme.colorScheme.surface,
            ),
          ),
        );
        if (widget.compact || widget.points.isEmpty) return painter;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanDown: (d) => _select(d.localPosition, size),
          onPanUpdate: (d) => _select(d.localPosition, size),
          onPanEnd: (_) => setState(() => _selected = null),
          onPanCancel: () => setState(() => _selected = null),
          child: painter,
        );
      },
    );
  }
}

/// Maps values to pixels; shared by painting and hit testing.
class _ChartLayout {
  _ChartLayout(this.size, this.points, {required this.compact}) {
    final values = points.map((p) => p.value);
    final lo = values.isEmpty ? 0.0 : values.reduce(math.min);
    final hi = values.isEmpty ? 1.0 : values.reduce(math.max);
    final range = hi - lo;
    final pad = range < 1e-12 ? math.max(hi.abs() * 0.002, 1e-4) : range * (compact ? 0.12 : 0.2);
    yMin = lo - pad;
    yMax = hi + pad;
    plot = compact
        ? Rect.fromLTRB(2, 4, size.width - 6, size.height - 4)
        : Rect.fromLTRB(6, 30, size.width - 70, size.height - 30);
  }

  final Size size;
  final List<RatePoint> points;
  final bool compact;
  late final double yMin;
  late final double yMax;
  late final Rect plot;

  double x(int i) => points.length == 1 ? plot.center.dx : plot.left + plot.width * i / (points.length - 1);

  double y(double value) => plot.bottom - (value - yMin) / (yMax - yMin) * plot.height;

  Offset at(int i) => Offset(x(i), y(points[i].value));

  int nearestIndex(double dx) {
    if (points.length < 2) return 0;
    final t = ((dx - plot.left) / plot.width).clamp(0.0, 1.0);
    return (t * (points.length - 1)).round();
  }
}

class _ChartPainter extends CustomPainter {
  _ChartPainter({
    required this.points,
    required this.color,
    required this.average,
    required this.compact,
    required this.progress,
    required this.selected,
    required this.gridColor,
    required this.labelColor,
    required this.tooltipColor,
    required this.tooltipText,
    required this.background,
  });

  final List<RatePoint> points;
  final Color color;
  final double? average;
  final bool compact;
  final double progress;
  final int? selected;
  final Color gridColor;
  final Color labelColor;
  final Color tooltipColor;
  final Color tooltipText;
  final Color background;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final layout = _ChartLayout(size, points, compact: compact);
    final plot = layout.plot;

    if (!compact) _paintGrid(canvas, layout);

    final line = _smoothPath(layout);
    final fill = Path.from(line)
      ..lineTo(layout.x(points.length - 1), plot.bottom)
      ..lineTo(layout.x(0), plot.bottom)
      ..close();

    // Reveal from left to right.
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, 0, plot.left + plot.width * progress + 8, size.height));
    canvas.drawPath(
      fill,
      Paint()
        ..shader = ui.Gradient.linear(plot.topCenter, plot.bottomCenter, [
          color.withValues(alpha: compact ? 0.30 : 0.34),
          color.withValues(alpha: 0.0),
        ]),
    );
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = compact ? 2.4 : 3.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
      line,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = compact ? 5 : 8
        ..color = color.withValues(alpha: 0.22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawPath(
      line,
      stroke
        ..shader = ui.Gradient.linear(plot.centerLeft, plot.centerRight, [
          Color.lerp(color, Brand.violet, 0.45)!,
          color,
        ]),
    );
    canvas.restore();

    final markers = ((progress - 0.75) / 0.25).clamp(0.0, 1.0);
    if (!compact && average != null) _paintAverage(canvas, layout, markers);
    if (!compact && points.length > 1) _paintExtremes(canvas, layout, markers);
    _paintLastPoint(canvas, layout, markers);
    if (!compact) _paintDates(canvas, layout);
    if (selected != null && !compact) _paintSelection(canvas, layout, selected!);
  }

  /// Smooth curve that never overshoots: each segment is an S-curve between neighbours.
  Path _smoothPath(_ChartLayout layout) {
    final path = Path()..moveTo(layout.at(0).dx, layout.at(0).dy);
    if (points.length == 1) {
      path.lineTo(layout.at(0).dx + 0.1, layout.at(0).dy);
      return path;
    }
    for (var i = 1; i < points.length; i++) {
      final a = layout.at(i - 1);
      final b = layout.at(i);
      final mid = (a.dx + b.dx) / 2;
      path.cubicTo(mid, a.dy, mid, b.dy, b.dx, b.dy);
    }
    return path;
  }

  void _paintGrid(Canvas canvas, _ChartLayout layout) {
    final plot = layout.plot;
    final values = points.map((p) => p.value);
    final hi = values.reduce(math.max);
    final lo = values.reduce(math.min);
    final levels = hi - lo < 1e-12 ? [hi] : [hi, (hi + lo) / 2, lo];
    for (final level in levels) {
      final y = layout.y(level);
      _dashed(canvas, Offset(plot.left, y), Offset(plot.right, y), gridColor, 1);
      _text(canvas, Fmt.rate(level), Offset(plot.right + 8, y - 8), labelColor, 11.5);
    }
  }

  void _paintAverage(Canvas canvas, _ChartLayout layout, double opacity) {
    final y = layout.y(average!);
    final plot = layout.plot;
    final paintColor = Brand.warning.withValues(alpha: 0.9 * opacity);
    _dashed(canvas, Offset(plot.left, y), Offset(plot.right, y), paintColor, 1.6, dash: 7, gap: 5);
    final label = _layoutText('среднее', 10.5, Colors.white, FontWeight.w700);
    final box = RRect.fromRectAndRadius(
      Rect.fromLTWH(plot.left + 4, y - label.height - 6, label.width + 12, label.height + 4),
      const Radius.circular(8),
    );
    canvas.drawRRect(box, Paint()..color = Brand.warning.withValues(alpha: opacity));
    label.paint(canvas, Offset(box.left + 6, box.top + 2));
  }

  void _paintExtremes(Canvas canvas, _ChartLayout layout, double opacity) {
    var minIndex = 0, maxIndex = 0;
    for (var i = 1; i < points.length; i++) {
      if (points[i].value < points[minIndex].value) minIndex = i;
      if (points[i].value > points[maxIndex].value) maxIndex = i;
    }
    if (points[minIndex].value == points[maxIndex].value) return;
    for (final (index, markerColor, below) in [(maxIndex, Brand.rise, false), (minIndex, Brand.fall, true)]) {
      final p = layout.at(index);
      canvas.drawCircle(p, 9, Paint()..color = markerColor.withValues(alpha: 0.22 * opacity));
      canvas.drawCircle(p, 5, Paint()..color = background.withValues(alpha: opacity));
      canvas.drawCircle(
        p,
        5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..color = markerColor.withValues(alpha: opacity),
      );
      final label = _layoutText(
        below ? 'мин' : 'макс',
        10.5,
        markerColor.withValues(alpha: opacity),
        FontWeight.w800,
      );
      final dx = (p.dx - label.width / 2).clamp(layout.plot.left, layout.plot.right - label.width);
      label.paint(canvas, Offset(dx, below ? p.dy + 10 : p.dy - 10 - label.height));
    }
  }

  void _paintLastPoint(Canvas canvas, _ChartLayout layout, double opacity) {
    final p = layout.at(points.length - 1);
    canvas.drawCircle(p, compact ? 7 : 11, Paint()..color = color.withValues(alpha: 0.25 * opacity));
    canvas.drawCircle(p, compact ? 3.5 : 5, Paint()..color = color.withValues(alpha: opacity));
    canvas.drawCircle(
      p,
      compact ? 3.5 : 5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white.withValues(alpha: opacity),
    );
  }

  void _paintDates(Canvas canvas, _ChartLayout layout) {
    final indices = <int>{0, points.length - 1, if (points.length > 4) (points.length - 1) ~/ 2};
    for (final i in indices) {
      final label = _layoutText(Fmt.short(points[i].date), 11.5, labelColor, FontWeight.w500);
      final dx = (layout.x(i) - label.width / 2).clamp(0.0, layout.plot.right - label.width);
      label.paint(canvas, Offset(dx, layout.plot.bottom + 10));
    }
  }

  void _paintSelection(Canvas canvas, _ChartLayout layout, int index) {
    final plot = layout.plot;
    final p = layout.at(index);
    canvas.drawLine(
      Offset(p.dx, plot.top - 8),
      Offset(p.dx, plot.bottom),
      Paint()
        ..color = color.withValues(alpha: 0.55)
        ..strokeWidth = 1.5,
    );
    canvas.drawCircle(p, 12, Paint()..color = color.withValues(alpha: 0.25));
    canvas.drawCircle(p, 6, Paint()..color = color);
    canvas.drawCircle(
      p,
      6,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = Colors.white,
    );

    final point = points[index];
    final date = _layoutText(
      '${Fmt.weekday(point.date)}, ${Fmt.dayMonth(point.date)}',
      11,
      tooltipText.withValues(alpha: 0.75),
      FontWeight.w500,
    );
    final value = _layoutText(Fmt.rate(point.value), 15, tooltipText, FontWeight.w800);
    final width = math.max(date.width, value.width) + 20;
    final height = date.height + value.height + 14;
    final left = (p.dx - width / 2).clamp(0.0, layout.size.width - width);
    final top = math.max(0.0, p.dy - height - 18);
    final rect = RRect.fromRectAndRadius(Rect.fromLTWH(left, top, width, height), const Radius.circular(12));
    canvas.drawRRect(
      rect.shift(const Offset(0, 3)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawRRect(rect, Paint()..color = tooltipColor);
    date.paint(canvas, Offset(left + 10, top + 6));
    value.paint(canvas, Offset(left + 10, top + 8 + date.height));
  }

  void _dashed(
    Canvas canvas,
    Offset a,
    Offset b,
    Color color,
    double width, {
    double dash = 4,
    double gap = 4,
  }) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = width;
    final length = (b - a).distance;
    final dir = (b - a) / length;
    for (var d = 0.0; d < length; d += dash + gap) {
      canvas.drawLine(a + dir * d, a + dir * math.min(d + dash, length), paint);
    }
  }

  TextPainter _layoutText(String text, double size, Color color, FontWeight weight) => TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontSize: size,
        color: color,
        fontWeight: weight,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  void _text(Canvas canvas, String text, Offset at, Color color, double size) =>
      _layoutText(text, size, color, FontWeight.w600).paint(canvas, at);

  @override
  bool shouldRepaint(_ChartPainter old) =>
      old.progress != progress ||
      old.selected != selected ||
      old.points != points ||
      old.color != color ||
      old.average != average ||
      old.gridColor != gridColor;
}
