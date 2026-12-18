import 'package:material_ui/material_ui.dart';

/// Accent inherited from the Miau Treino visual identity.
const miauPink = Color(0xFFD84678);

/// Visual presets derived from the existing Miau Treino app.
enum MiauPalette {
  original(
    'Original',
    0xFFC0447B,
    0xFFFFF3F7,
    0xFF191419,
    0xFF302630,
    0xFFC0447B,
  ),
  neutral('Neutro', 0xFF527A78, 0xFFF3F6F5, 0xFF151B1C, 0xFF253031, 0xFF405E60),
  lavender(
    'Lavanda',
    0xFF8163B4,
    0xFFF4EEFF,
    0xFF1B1623,
    0xFF30283D,
    0xFF7656A6,
  ),
  matcha('Matcha', 0xFF64834D, 0xFFF1F6E9, 0xFF171C14, 0xFF293323, 0xFF4F6D3C),
  peach('Pêssego', 0xFFBC795A, 0xFFFFF2E8, 0xFF221813, 0xFF3A2A22, 0xFF995B40),
  sky('Céu', 0xFF527FAF, 0xFFEEF6FF, 0xFF141D27, 0xFF253445, 0xFF406A96);

  const MiauPalette(
    this.label,
    this.seed,
    this.light,
    this.dark,
    this.darkCard,
    this.header,
  );
  final String label;
  final int seed, light, dark, darkCard, header;
}

/// Builds the opt-in Miau theme. Existing apps can keep their current theme.
ThemeData miauTheme(
  Brightness brightness, {
  MiauPalette palette = MiauPalette.original,
  bool useBundledFonts = true,
}) {
  final dark = brightness == Brightness.dark;
  final fontPackage = useBundledFonts ? 'miau_sdk' : null;
  final paper = Color(dark ? palette.dark : palette.light);
  final card = dark ? Color(palette.darkCard) : Colors.white;
  final base = ColorScheme.fromSeed(
    seedColor: Color(palette.seed),
    brightness: brightness,
  );
  final ink = base.onSurface;
  final tint = base.primaryContainer;
  final scheme = base.copyWith(surface: paper, surfaceContainerHigh: card);

  return ThemeData(
    useMaterial3: true,
    fontFamily: 'Nunito',
    package: fontPackage,
    colorScheme: scheme,
    primaryColor: Color(palette.header),
    cardTheme: CardThemeData(color: card, surfaceTintColor: Colors.transparent),
    scaffoldBackgroundColor: paper,
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: card,
      indicatorColor: tint,
    ),
    dialogTheme: DialogThemeData(backgroundColor: card),
    textTheme: TextTheme(
      headlineSmall: TextStyle(
        color: ink,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.4,
        fontFamily: 'Quicksand',
        package: fontPackage,
      ),
      titleLarge: TextStyle(
        color: ink,
        fontWeight: FontWeight.w800,
        fontFamily: 'Quicksand',
        package: fontPackage,
      ),
      titleMedium: TextStyle(color: ink, fontWeight: FontWeight.w700),
      bodyMedium: TextStyle(color: ink),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? tint : paper,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
    ),
  );
}
