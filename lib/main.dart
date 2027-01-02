import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' show FlutterQuillLocalizations;
import 'package:google_fonts/google_fonts.dart';
import 'screens/home_screen.dart';
import 'theme/app_colors.dart';
import 'theme/app_metrics.dart';
import 'theme/fonts.dart';
import 'theme/theme_controller.dart';
import 'utils/date_format.dart';
import 'utils/notifications.dart';
import 'utils/region.dart';

/// Typed design type scale:
///   Lora (display)  — note titles, empty state headers, markdown headings
///   DM Sans (UI)    — body, list items, labels, metadata
///   JetBrains Mono  — code, timestamps, word counts

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ThemeController.create();
  await NotificationService.initialize();
  await Region.load();
  runApp(const MainApp());
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = ThemeController.instance!;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final palette = controller.palette;
        final font = controller.font;
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'Typed',
          theme: _buildTheme(palette.light, Brightness.light, font),
          darkTheme: _buildTheme(palette.dark, Brightness.dark, font),
          themeMode: controller.mode,
          // The note editor's own strings (it only needs them for links,
          // which Typed does not offer, but it must never fail to find them).
          localizationsDelegates: const [
            FlutterQuillLocalizations.delegate,
            RegionLocalizations.delegate,
          ],
          // Embedded hosts (preview panes, odd webview shells) can report
          // bogus safe-area insets larger than the window itself, which
          // pushes the whole UI off-screen. Sanitize once, app-wide.
          builder: (context, child) {
            final mq = MediaQuery.of(context);
            clock24 = mq.alwaysUse24HourFormat;
            EdgeInsets clampInset(EdgeInsets e) => EdgeInsets.fromLTRB(
              e.left.clamp(0.0, 60.0),
              e.top.clamp(0.0, 60.0),
              e.right.clamp(0.0, 60.0),
              e.bottom.clamp(0.0, 60.0),
            );
            return MediaQuery(
              data: mq.copyWith(
                padding: clampInset(mq.padding),
                viewPadding: clampInset(mq.viewPadding),
                // Large system font scales blow out fixed-height chrome
                // (finance summary cards, dense rows). Clamp app-wide; 1.3
                // keeps accessibility headroom without breaking layouts.
                textScaler: mq.textScaler.clamp(
                  minScaleFactor: 1.0,
                  maxScaleFactor: 1.3,
                ),
              ),
              child: child!,
            );
          },
          // HomeScreen renders the same brand mark while loading; a
          // separate splash screen only added a fixed 1.5 s delay.
          home: const HomeScreen(),
        );
      },
    );
  }

  ThemeData _buildTheme(
    AppColors colors,
    Brightness brightness,
    FontOption font,
  ) {
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorSchemeSeed: colors.accent,
      scaffoldBackgroundColor: colors.bg,
    );
    // DM Sans / Outfit / JetBrains Mono have no glyph for ₱ (U+20B1): any
    // plain string with a peso amount ("Net ₱14,820.00 · 2 entries", the
    // amount placeholder) drew a tofu box. A fallback on every theme style
    // reaches each Text that inherits from it; the money spans in
    // finance_utils already do this per span.
    final textTheme = _buildTextTheme(
      base.textTheme,
      colors,
      font,
    ).apply(fontFamilyFallback: const ['Roboto', 'Noto Sans', 'sans-serif']);
    // AppRadius is the single radius scale (theme/app_metrics.dart): buttons are
    // card-class controls, sheets and dialogs are panels. Material 3's pill
    // buttons and 28px sheet corners are off-scale, so they are overridden here.
    final controlShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.card),
    );
    final panelShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.panel),
    );
    final chipShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.chip),
    );
    return base.copyWith(
      textTheme: textTheme,
      extensions: [colors],
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(shape: controlShape),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(shape: controlShape),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(shape: controlShape),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(shape: controlShape),
      ),
      bottomSheetTheme: base.bottomSheetTheme.copyWith(shape: panelShape),
      dialogTheme: base.dialogTheme.copyWith(shape: panelShape),
      chipTheme: base.chipTheme.copyWith(shape: chipShape),
      // Floating, rounded: sits above the mobile dock as a sibling of it
      // instead of a full-width slab underneath.
      snackBarTheme: base.snackBarTheme.copyWith(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.panel),
        ),
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      ),
      tooltipTheme: base.tooltipTheme.copyWith(
        decoration: BoxDecoration(
          color:
              (base.tooltipTheme.decoration as BoxDecoration?)?.color ??
              base.colorScheme.inverseSurface,
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
      ),
      popupMenuTheme: base.popupMenuTheme.copyWith(shape: controlShape),
    );
  }

  // Sizes come from AppType, the one type scale (docs/VISUAL-IDENTITY.md).
  TextTheme _buildTextTheme(TextTheme base, AppColors colors, FontOption font) {
    if (!font.usesGoogleFonts) {
      return base.copyWith(
        displayLarge: TextStyle(
          fontSize: AppType.t28,
          fontWeight: FontWeight.w700,
          color: colors.fg,
          letterSpacing: -0.02,
        ),
        displayMedium: TextStyle(
          fontSize: AppType.t22,
          fontWeight: FontWeight.w500,
          color: colors.fg,
          letterSpacing: -0.015,
        ),
        displaySmall: TextStyle(
          fontSize: AppType.t15,
          fontWeight: FontWeight.w600,
          color: colors.fg,
          letterSpacing: -0.01,
        ),
        titleLarge: TextStyle(
          fontSize: AppType.t22,
          fontWeight: FontWeight.w600,
          color: colors.fg,
          height: 1.2,
        ),
        titleMedium: TextStyle(
          fontSize: AppType.t15,
          fontWeight: FontWeight.w500,
          color: colors.fg,
          height: 1.35,
        ),
        titleSmall: TextStyle(
          fontSize: AppType.t13_5,
          fontWeight: FontWeight.w500,
          color: colors.fg,
          height: 1.0,
        ),
        bodyLarge: TextStyle(
          fontSize: AppType.t15,
          fontWeight: FontWeight.w400,
          color: colors.fg,
          height: 1.6,
        ),
        bodyMedium: TextStyle(
          fontSize: AppType.t13_5,
          fontWeight: FontWeight.w400,
          color: colors.fg,
        ),
        bodySmall: TextStyle(
          fontSize: AppType.t12,
          fontWeight: FontWeight.w400,
          color: colors.muted,
          height: 1.3,
        ),
        labelLarge: TextStyle(
          fontSize: AppType.t13_5,
          fontWeight: FontWeight.w500,
          color: colors.fg,
          height: 1.0,
        ),
        labelMedium: TextStyle(
          fontSize: AppType.t11,
          fontWeight: FontWeight.w600,
          color: colors.muted,
          letterSpacing: 0.08,
          height: 1.2,
        ),
        labelSmall: TextStyle(
          fontSize: AppType.t11,
          fontWeight: FontWeight.w400,
          color: colors.muted,
          letterSpacing: 0.04,
          fontFamily: font.monoFontFamily,
        ),
      );
    }

    return GoogleFonts.dmSansTextTheme(base).copyWith(
      displayLarge: _gf(
        font.displayFontFamily ?? font.uiFontFamily,
        AppType.t28,
        FontWeight.w700,
        colors.fg,
        letterSpacing: -0.02,
      ),
      displayMedium: _gf(
        font.uiFontFamily,
        AppType.t22,
        FontWeight.w500,
        colors.fg,
        letterSpacing: -0.015,
      ),
      displaySmall: _gf(
        font.uiFontFamily,
        AppType.t15,
        FontWeight.w600,
        colors.fg,
        letterSpacing: -0.01,
      ),
      titleLarge: _gf(
        font.displayFontFamily ?? font.uiFontFamily,
        AppType.t22,
        FontWeight.w600,
        colors.fg,
        height: 1.2,
      ),
      titleMedium: _gf(
        font.uiFontFamily,
        AppType.t15,
        FontWeight.w500,
        colors.fg,
        height: 1.35,
      ),
      titleSmall: _gf(
        font.uiFontFamily,
        AppType.t13_5,
        FontWeight.w500,
        colors.fg,
        height: 1.0,
      ),
      bodyLarge: _gf(
        font.uiFontFamily,
        AppType.t15,
        FontWeight.w400,
        colors.fg,
        height: 1.6,
      ),
      bodyMedium: _gf(
        font.uiFontFamily,
        AppType.t13_5,
        FontWeight.w400,
        colors.fg,
      ),
      bodySmall: _gf(
        font.uiFontFamily,
        AppType.t12,
        FontWeight.w400,
        colors.muted,
        height: 1.3,
      ),
      labelLarge: _gf(
        font.uiFontFamily,
        AppType.t13_5,
        FontWeight.w500,
        colors.fg,
        height: 1.0,
      ),
      labelMedium: _gf(
        font.uiFontFamily,
        AppType.t11,
        FontWeight.w600,
        colors.muted,
        letterSpacing: 0.08,
        height: 1.2,
      ),
      labelSmall: GoogleFonts.jetBrainsMono(
        fontSize: AppType.t11,
        fontWeight: FontWeight.w400,
        color: colors.muted,
        letterSpacing: 0.04,
      ),
    );
  }

  TextStyle _gf(
    String family,
    double? size,
    FontWeight? weight,
    Color? color, {
    double? letterSpacing,
    double? height,
  }) {
    return GoogleFonts.getFont(
      family,
      fontSize: size,
      fontWeight: weight,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
    );
  }
}
