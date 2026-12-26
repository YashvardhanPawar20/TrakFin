import 'package:flutter/material.dart';

/// TrakFin's colours. Marigold is for voice and "today"; money coming in is
/// leaf green; everything else stays quiet so those two mean something.
@immutable
class TfColors extends ThemeExtension<TfColors> {
  final Color canvas, card, line, ink, muted;
  final Color hero, onHero, heroMuted, heroTrack, heroBar;
  final Color accent, onAccent, income, danger, warning;

  const TfColors({
    required this.canvas,
    required this.card,
    required this.line,
    required this.ink,
    required this.muted,
    required this.hero,
    required this.onHero,
    required this.heroMuted,
    required this.heroTrack,
    required this.heroBar,
    required this.accent,
    required this.onAccent,
    required this.income,
    required this.danger,
    required this.warning,
  });

  static const marigold = Color(0xFFFFBF1F);
  static const indigo = Color(0xFF1D1B45);

  static const light = TfColors(
    canvas: Color(0xFFF3F4F8),
    card: Color(0xFFFFFFFF),
    line: Color(0xFFE1E3EC),
    ink: indigo,
    muted: Color(0xFF62627F),
    hero: marigold,
    onHero: indigo,
    heroMuted: Color(0xFF5A4715),
    heroTrack: Color(0xFFF2AC00),
    heroBar: Color(0xFFD98500),
    accent: indigo,
    onAccent: Color(0xFFFFFFFF),
    income: Color(0xFF0B7A50),
    danger: Color(0xFFC4314B),
    warning: Color(0xFF9A5B00),
  );

  static const dark = TfColors(
    canvas: Color(0xFF121127),
    card: Color(0xFF1E1D3A),
    line: Color(0xFF33325A),
    ink: Color(0xFFF4F3FB),
    muted: Color(0xFFA9A8C6),
    hero: Color(0xFF2B2963),
    onHero: Color(0xFFFFFFFF),
    heroMuted: Color(0xFFC6C4EC),
    heroTrack: Color(0xFF3F3C80),
    heroBar: Color(0xFF7D79CF),
    accent: marigold,
    onAccent: indigo,
    income: Color(0xFF55D69A),
    danger: Color(0xFFFF8094),
    warning: Color(0xFFFFC04D),
  );

  @override
  TfColors copyWith() => this;

  @override
  TfColors lerp(TfColors? other, double t) => t < 0.5 ? this : (other ?? this);
}

extension TfContext on BuildContext {
  TfColors get tf => Theme.of(this).extension<TfColors>()!;
  bool get reduceMotion => MediaQuery.disableAnimationsOf(this);
}

/// The wide cut, for amounts and screen titles.
TextStyle display(double size, Color color) => TextStyle(
  fontFamily: 'AnekDisplay',
  fontWeight: FontWeight.w700,
  fontSize: size,
  height: 1.05,
  color: color,
  fontFeatures: const [FontFeature.tabularFigures()],
);

class TrakFinTheme {
  static final ThemeData lightTheme = _build(TfColors.light, Brightness.light);
  static final ThemeData darkTheme = _build(TfColors.dark, Brightness.dark);

  static ThemeData _build(TfColors c, Brightness brightness) {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: TfColors.indigo,
          brightness: brightness,
        ).copyWith(
          primary: c.accent,
          onPrimary: c.onAccent,
          secondary: TfColors.marigold,
          onSecondary: TfColors.indigo,
          surface: c.card,
          onSurface: c.ink,
          onSurfaceVariant: c.muted,
          outline: c.line,
          outlineVariant: c.line,
          error: c.danger,
        );
    OutlineInputBorder field(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: color, width: width),
        );
    const buttonText = TextStyle(
      fontFamily: 'Anek',
      fontSize: 17,
      fontWeight: FontWeight.w600,
    );
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: 'Anek',
      extensions: [c],
      scaffoldBackgroundColor: c.canvas,
      dividerTheme: DividerThemeData(color: c.line, thickness: 1, space: 1),
      appBarTheme: AppBarTheme(
        backgroundColor: c.canvas,
        foregroundColor: c.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: display(24, c.ink),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.canvas,
        labelStyle: TextStyle(color: c.muted),
        hintStyle: TextStyle(color: c.muted),
        border: field(c.line),
        enabledBorder: field(c.line),
        focusedBorder: field(c.accent, 2),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.accent,
          foregroundColor: c.onAccent,
          minimumSize: const Size(64, 54),
          textStyle: buttonText,
          shape: buttonShape,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: c.ink,
          minimumSize: const Size(64, 54),
          side: BorderSide(color: c.line, width: 1.5),
          textStyle: buttonText,
          shape: buttonShape,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.ink,
          textStyle: buttonText.copyWith(fontSize: 16),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.card,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: c.line,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.card,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: display(21, c.ink),
        contentTextStyle: TextStyle(
          fontFamily: 'Anek',
          fontSize: 16,
          height: 1.4,
          color: c.muted,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: c.ink,
        contentTextStyle: TextStyle(
          fontFamily: 'Anek',
          fontSize: 16,
          fontWeight: FontWeight.w500,
          color: c.canvas,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: c.accent),
    );
  }
}
