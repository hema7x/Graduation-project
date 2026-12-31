import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_state.dart';

const brand = Color(0xFF0B6B6B);
const navy = Color(0xFF132F3A);
const danger = Color(0xFFDC2626);

/// The colors of the website, for the light and the dark theme.
class Palette {
  const Palette._(this.page, this.card, this.soft, this.border, this.text, this.muted, this.link);

  final Color page, card, soft, border, text, muted, link;

  static const light = Palette._(Color(0xFFF8FAFC), Colors.white, Color(0xFFF1F5F9), Color(0xFFE2E8F0), navy, Color(0xFF64748B), brand);
  static const dark = Palette._(Color(0xFF0D1B21), Color(0xFF1A2B33), Color(0xFF22353E), Color(0xFF38515B), Color(0xFFE6EEF0), Color(0xFF9FB3BA), Color(0xFF5EEAD4));

  static Palette of(BuildContext context) => Theme.of(context).brightness == Brightness.dark ? dark : light;
}

/// Text with its own weight. Each weight is a separate font file, so a plain TextStyle would only look bold.
TextStyle appText({Color? color, double? fontSize, FontWeight? fontWeight}) =>
    (app.arabic ? GoogleFonts.cairo : GoogleFonts.plusJakartaSans)(color: color, fontSize: fontSize, fontWeight: fontWeight);

ThemeData buildTheme({required bool dark, required bool arabic}) {
  final palette = dark ? Palette.dark : Palette.light;
  final base = ThemeData(
    brightness: dark ? Brightness.dark : Brightness.light,
    colorScheme: ColorScheme.fromSeed(seedColor: brand, brightness: dark ? Brightness.dark : Brightness.light)
        .copyWith(primary: brand, onPrimary: Colors.white, surface: palette.card, onSurface: palette.text, error: dark ? const Color(0xFFF87171) : danger),
  );
  final text = (arabic ? GoogleFonts.cairoTextTheme(base.textTheme) : GoogleFonts.plusJakartaSansTextTheme(base.textTheme))
      .apply(bodyColor: palette.text, displayColor: palette.text);
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: color, width: width));
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  final label = appText(fontSize: 15, fontWeight: FontWeight.w600);

  return base.copyWith(
    textTheme: text,
    scaffoldBackgroundColor: palette.page,
    canvasColor: palette.card,
    dividerTheme: DividerThemeData(color: palette.border, space: 1, thickness: 1),
    appBarTheme: AppBarTheme(
      backgroundColor: palette.card,
      surfaceTintColor: Colors.transparent,
      foregroundColor: palette.text,
      centerTitle: false,
      titleTextStyle: appText(color: palette.text, fontWeight: FontWeight.w700, fontSize: 18),
      shape: Border(bottom: BorderSide(color: palette.border)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: palette.card,
      titleTextStyle: appText(color: palette.text, fontWeight: FontWeight.w700, fontSize: 18),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: palette.card,
      surfaceTintColor: Colors.transparent,
      indicatorColor: brand,
      iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(color: states.contains(WidgetState.selected) ? Colors.white : palette.muted)),
      labelTextStyle: WidgetStatePropertyAll(appText(fontSize: 11, fontWeight: FontWeight.w600, color: palette.text)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: palette.card,
      hintStyle: TextStyle(color: palette.muted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: border(palette.border),
      enabledBorder: border(palette.border),
      disabledBorder: border(palette.border),
      focusedBorder: border(brand, 2),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: brand,
        foregroundColor: Colors.white,
        disabledBackgroundColor: brand.withValues(alpha: 0.5),
        disabledForegroundColor: Colors.white,
        minimumSize: const Size(0, 48),
        shape: shape,
        textStyle: label,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: palette.text,
        backgroundColor: palette.card,
        minimumSize: const Size(0, 48),
        side: BorderSide(color: palette.border),
        shape: shape,
        textStyle: label,
      ),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: palette.link, textStyle: label)),
  );
}
