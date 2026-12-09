import 'package:flutter/material.dart';

/// Brand colours shared by both themes.
abstract final class Brand {
  static const indigo = Color(0xFF4F46E5);
  static const violet = Color(0xFF7C3AED);
  static const fuchsia = Color(0xFFC026D3);
  static const night = Color(0xFF1E1B4B);

  static const gradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [indigo, violet, fuchsia],
    stops: [0, 0.55, 1],
  );

  static const rise = Color(0xFF22C55E);
  static const fall = Color(0xFFF43F5E);
  static const flat = Color(0xFF94A3B8);
  static const warning = Color(0xFFF59E0B);
}

/// Extra colours that Material's ColorScheme does not have.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.card,
    required this.cardBorder,
    required this.key,
    required this.keyPressed,
    required this.muted,
    required this.chartGrid,
  });

  final Color card;
  final Color cardBorder;
  final Color key;
  final Color keyPressed;
  final Color muted;
  final Color chartGrid;

  static AppPalette of(BuildContext context) => Theme.of(context).extension<AppPalette>()!;

  @override
  AppPalette copyWith({
    Color? card,
    Color? cardBorder,
    Color? key,
    Color? keyPressed,
    Color? muted,
    Color? chartGrid,
  }) => AppPalette(
    card: card ?? this.card,
    cardBorder: cardBorder ?? this.cardBorder,
    key: key ?? this.key,
    keyPressed: keyPressed ?? this.keyPressed,
    muted: muted ?? this.muted,
    chartGrid: chartGrid ?? this.chartGrid,
  );

  @override
  AppPalette lerp(AppPalette? other, double t) {
    if (other == null) return this;
    return AppPalette(
      card: Color.lerp(card, other.card, t)!,
      cardBorder: Color.lerp(cardBorder, other.cardBorder, t)!,
      key: Color.lerp(key, other.key, t)!,
      keyPressed: Color.lerp(keyPressed, other.keyPressed, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      chartGrid: Color.lerp(chartGrid, other.chartGrid, t)!,
    );
  }
}

abstract final class AppTheme {
  static ThemeData light() => _build(
    Brightness.light,
    background: const Color(0xFFF3F3FB),
    surface: Colors.white,
    palette: const AppPalette(
      card: Colors.white,
      cardBorder: Color(0x140F172A),
      key: Color(0xFFFFFFFF),
      keyPressed: Color(0xFFE9E8FF),
      muted: Color(0xFF64748B),
      chartGrid: Color(0x140F172A),
    ),
  );

  static ThemeData dark() => _build(
    Brightness.dark,
    background: const Color(0xFF0B0B17),
    surface: const Color(0xFF14142A),
    palette: const AppPalette(
      card: Color(0xFF15152B),
      cardBorder: Color(0x1FFFFFFF),
      key: Color(0xFF1A1A33),
      keyPressed: Color(0xFF2B2A55),
      muted: Color(0xFF9CA3C4),
      chartGrid: Color(0x1AFFFFFF),
    ),
  );

  static ThemeData _build(
    Brightness brightness, {
    required Color background,
    required Color surface,
    required AppPalette palette,
  }) {
    final scheme = ColorScheme.fromSeed(seedColor: Brand.violet, brightness: brightness).copyWith(
      primary: brightness == Brightness.dark ? const Color(0xFFA5A6FF) : Brand.indigo,
      surface: surface,
    );
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      brightness: brightness,
      scaffoldBackgroundColor: background,
      extensions: [palette],
      splashFactory: InkSparkle.splashFactory,
    );
    return base.copyWith(
      textTheme: base.textTheme
          .apply(fontFamily: 'Roboto')
          .copyWith(
            displayLarge: base.textTheme.displayLarge?.copyWith(
              fontWeight: FontWeight.w700,
              letterSpacing: -1.5,
            ),
            headlineMedium: base.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
            ),
            titleLarge: base.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        indicatorColor: scheme.primary.withValues(alpha: 0.16),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
        height: 72,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      ),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      cardTheme: CardThemeData(
        color: palette.card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: palette.cardBorder),
        ),
      ),
    );
  }
}
