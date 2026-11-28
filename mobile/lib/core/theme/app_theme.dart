import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../motion/motion.dart';
import 'app_palette.dart';
import 'tokens.dart';

/// Construit le thème complet à partir de la couleur principale.
///
/// Base = kit (palette dérivée + échelle typographique Poppins), étendue pour
/// GlowUp avec les thèmes de composants Material : ainsi les champs, boutons,
/// puces, interrupteurs, feuilles et dialogues de TOUS les écrans suivent la
/// charte sans retouche locale.
ThemeData buildAppTheme({
  Color seed = AppConfig.primaryColor,
  Brightness brightness = Brightness.light,
  bool serifHeadings = AppConfig.serifHeadings,
}) {
  final c = AppPalette.fromSeed(
    seed,
    brightness,
    lightBackground: AppConfig.lightBackground,
    lightInk: AppConfig.lightInk,
    decor: AppConfig.decorColor,
  );

  // Polices embarquées (pubspec) : Poppins pour le texte, Playfair Display
  // pour les titres quand AppConfig.serifHeadings (display, headline et
  // titleLarge : titres d'écran, noms de salon/prestation).
  const family = 'Poppins';
  final base = ThemeData(brightness: brightness).textTheme;
  final body = base.apply(fontFamily: family);
  final head = serifHeadings ? base.apply(fontFamily: 'PlayfairDisplay') : body;

  TextStyle? s(TextStyle? b, double size, FontWeight w,
          {Color? color, double? height, double? spacing}) =>
      b?.copyWith(
        fontSize: size,
        fontWeight: w,
        color: color ?? c.ink,
        height: height,
        letterSpacing: spacing,
      );

  final headWeight = serifHeadings ? FontWeight.w500 : FontWeight.w600;
  final textTheme = TextTheme(
    displayLarge: s(head.displayLarge, 40, headWeight, height: 1.05, spacing: -1),
    displayMedium: s(head.displayMedium, 32, headWeight, height: 1.1, spacing: -.5),
    displaySmall: s(head.displaySmall, 28, headWeight, height: 1.12, spacing: -.5),
    headlineLarge: s(head.headlineLarge, 28, headWeight, height: 1.15, spacing: -.4),
    headlineMedium: s(head.headlineMedium, 24, headWeight, height: 1.15, spacing: -.3),
    headlineSmall: s(head.headlineSmall, 20, headWeight, height: 1.2, spacing: -.2),
    titleLarge: s(head.titleLarge, 20, headWeight, height: 1.2, spacing: -.2),
    titleMedium: s(body.titleMedium, 18, FontWeight.w500, height: 1.25),
    titleSmall: s(body.titleSmall, 15, FontWeight.w500, height: 1.3),
    bodyLarge: s(body.bodyLarge, 16, FontWeight.w400, height: 1.4),
    bodyMedium: s(body.bodyMedium, 14, FontWeight.w400, height: 1.4),
    bodySmall: s(body.bodySmall, 12, FontWeight.w400, color: c.inkMuted, height: 1.35),
    labelLarge: s(body.labelLarge, 14, FontWeight.w500),
    labelMedium: s(body.labelMedium, 12, FontWeight.w500),
    // Eyebrow : à afficher en capitales (`text.toUpperCase()`).
    labelSmall: s(body.labelSmall, 10, FontWeight.w500, color: c.inkMuted, spacing: 2),
  );

  final scheme = ColorScheme.fromSeed(
    seedColor: seed,
    brightness: brightness,
  ).copyWith(
    primary: c.primary,
    onPrimary: c.onPrimary,
    primaryContainer: c.primarySoft,
    onPrimaryContainer: c.primary,
    secondary: c.ink,
    onSecondary: c.onInk,
    surface: c.surface,
    onSurface: c.ink,
    onSurfaceVariant: c.inkMuted,
    surfaceContainerHighest: c.bg,
    outline: c.line,
    outlineVariant: c.line,
    error: c.danger,
  );

  OutlineInputBorder pill(Color color, [double width = 1]) => OutlineInputBorder(
        borderRadius: AppRadius.field,
        borderSide: BorderSide(color: color, width: width),
      );

  final buttonText = textTheme.labelLarge;

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    fontFamily: family,
    colorScheme: scheme,
    scaffoldBackgroundColor: c.bg,
    canvasColor: c.bg,
    textTheme: textTheme,
    primaryTextTheme: textTheme,
    dividerColor: c.line,
    splashFactory: InkSparkle.splashFactory,
    extensions: [c],
    iconTheme: IconThemeData(color: c.ink, size: 22),
    appBarTheme: AppBarTheme(
      backgroundColor: c.bg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: c.ink,
      titleTextStyle: textTheme.titleMedium,
      centerTitle: false,
    ),
    // Champs : pilule `surface`, bordure `line` 1 px, focus `ink`.
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surface,
      contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg, vertical: AppSpacing.md),
      prefixIconColor: c.inkMuted,
      suffixIconColor: c.inkMuted,
      border: pill(c.line),
      enabledBorder: pill(c.line),
      focusedBorder: pill(c.ink, 1.4),
      errorBorder: pill(c.danger),
      focusedErrorBorder: pill(c.danger, 1.4),
      disabledBorder: pill(c.line),
      floatingLabelBehavior: FloatingLabelBehavior.never,
      labelStyle: textTheme.bodyMedium?.copyWith(color: c.inkMuted),
      hintStyle: textTheme.bodyLarge?.copyWith(color: c.inkMuted),
      helperStyle: textTheme.bodySmall,
      errorStyle: textTheme.bodySmall?.copyWith(color: c.danger),
    ),
    // Bouton principal : pilule `ink`, hauteur 56.
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: c.ink,
        foregroundColor: c.onInk,
        disabledBackgroundColor: c.ink.withValues(alpha: .35),
        disabledForegroundColor: c.onInk,
        minimumSize: const Size.fromHeight(56),
        shape: const StadiumBorder(),
        textStyle: buttonText,
        elevation: 0,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: c.ink,
        foregroundColor: c.onInk,
        minimumSize: const Size.fromHeight(56),
        shape: const StadiumBorder(),
        textStyle: buttonText,
        elevation: 0,
      ),
    ),
    // Secondaire : pilule `surface` + bordure `line`.
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        backgroundColor: c.surface,
        foregroundColor: c.ink,
        minimumSize: const Size.fromHeight(52),
        shape: const StadiumBorder(),
        side: BorderSide(color: c.line),
        textStyle: buttonText,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.ink,
        textStyle: buttonText,
        shape: const StadiumBorder(),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(foregroundColor: c.ink),
    ),
    chipTheme: ChipThemeData(
      shape: const StadiumBorder(),
      side: BorderSide(color: c.line),
      backgroundColor: c.surface,
      selectedColor: c.ink,
      checkmarkColor: c.onInk,
      labelStyle: textTheme.labelLarge,
      secondaryLabelStyle: textTheme.labelLarge?.copyWith(color: c.onInk),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
    ),
    dropdownMenuTheme: DropdownMenuThemeData(textStyle: textTheme.bodyLarge),
    dividerTheme: DividerThemeData(color: c.line, thickness: 1, space: 1),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
          (st) => st.contains(WidgetState.selected) ? c.onInk : c.inkMuted),
      trackColor: WidgetStateProperty.resolveWith(
          (st) => st.contains(WidgetState.selected) ? c.ink : c.line),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
          (st) => st.contains(WidgetState.selected) ? c.ink : Colors.transparent),
      checkColor: WidgetStateProperty.all(c.onInk),
      side: BorderSide(color: c.line, width: 1.5),
    ),
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith(
          (st) => st.contains(WidgetState.selected) ? c.ink : c.inkMuted),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: c.ink,
      inactiveTrackColor: c.line,
      thumbColor: c.ink,
      overlayColor: c.primarySoft,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: c.ink,
      linearTrackColor: c.line,
      circularTrackColor: c.line,
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: c.onInk,
      unselectedLabelColor: c.inkMuted,
      labelStyle: textTheme.labelLarge,
      unselectedLabelStyle: textTheme.labelLarge,
      dividerColor: Colors.transparent,
      indicatorSize: TabBarIndicatorSize.tab,
      indicator: BoxDecoration(color: c.ink, borderRadius: AppRadius.pill),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: false,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.sheet),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: AppRadius.card),
      titleTextStyle: textTheme.titleMedium,
      contentTextStyle: textTheme.bodyMedium,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: c.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: AppRadius.content),
      textStyle: textTheme.bodyMedium,
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      headerBackgroundColor: c.ink,
      headerForegroundColor: c.onInk,
      shape: RoundedRectangleBorder(borderRadius: AppRadius.card),
    ),
    timePickerTheme: TimePickerThemeData(
      backgroundColor: c.surface,
      shape: RoundedRectangleBorder(borderRadius: AppRadius.card),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: c.ink,
      contentTextStyle: textTheme.bodyMedium?.copyWith(color: c.onInk),
      shape: RoundedRectangleBorder(borderRadius: AppRadius.pill),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: c.ink,
      textColor: c.ink,
      titleTextStyle: textTheme.bodyLarge,
      subtitleTextStyle: textTheme.bodySmall,
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: c.ink,
      selectionColor: c.primarySoft,
      selectionHandleColor: c.primary,
    ),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: _FadeThroughBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
    }),
  );
}

/// Transition de page Android : glissement horizontal léger + fondu
/// (référence kit « shared axis »). Coupée si les animations sont réduites.
class _FadeThroughBuilder extends PageTransitionsBuilder {
  const _FadeThroughBuilder();

  @override
  Duration get transitionDuration => AppDurations.page;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (reduceMotion(context)) return child;
    final inCurve = CurvedAnimation(parent: animation, curve: AppCurves.page);
    final outCurve =
        CurvedAnimation(parent: secondaryAnimation, curve: AppCurves.page);
    return SlideTransition(
      position: Tween(begin: const Offset(.08, 0), end: Offset.zero)
          .animate(inCurve),
      child: FadeTransition(
        opacity: inCurve,
        child: SlideTransition(
          position: Tween(begin: Offset.zero, end: const Offset(-.04, 0))
              .animate(outCurve),
          child: FadeTransition(
            opacity: Tween(begin: 1.0, end: .6).animate(outCurve),
            child: child,
          ),
        ),
      ),
    );
  }
}
