// Keihi design tokens (brand colours, light/dark colour schemes, Figtree text styles, spacing, radii, shadows) and the app theme built from them. See docs/design.md.
import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'appearance.dart';
import 'contrast.dart';
import 'opaque_page_transitions.dart';

/// Brand colours, taken from the app icon (a white winking face on yellow, charcoal outline).
abstract final class KeihiColors {
  static const yellow = Color(0xFFFDC93A); // brand yellow, the default accent
  static const yellowLight = Color(0xFFFFE45A); // gradient start
  static const yellowDeep = Color(0xFFFDB92A); // gradient end
  static const charcoal = Color(0xFF3F3D3B); // outline of the icon; text on yellow (7.0:1)
  static const offWhite = Color(0xFFFDFDFB); // light background
  static const coin = Color(0xFFF7B500); // coin gold: tax relief highlights (fill only, never text)

  /// Yellow is too light for text or icons on a light background (1.5:1), so text "in the accent colour"
  /// uses this amber instead (6.3:1 on off-white).
  static const amberInk = Color(0xFF7A5A00);
  static const paleYellow = Color(0xFFFFF0C2); // selected chips and the nav indicator with the yellow accent

  // The three roles ("two colours that get along, one that gets clicked"). SURFACE and INK never change; the
  // accent setting (themeColor) only changes ACCENT.
  static const surface = offWhite; // SURFACE: page backgrounds in light mode
  static const ink = charcoal; // INK: text and icons in light mode, text on accent fills
  static const accent = yellow; // ACCENT: the one solid fill per screen (the default accent)
  static const surfaceDark = Color(0xFF1C1B1A); // SURFACE in dark mode (ink-based)
  static const cream = Color(0xFFEDEAE4); // text and icons in dark mode (14.3:1 on surfaceDark)

  // Status only (budget ring, trends, errors, success); never decoration. Text-safe (4.5:1) on their surface.
  static const goodLight = Color(0xFF2E7D4F);
  static const goodDark = Color(0xFF7CCB98);
  static const warnLight = Color(0xFF9A5B00);
  static const warnDark = Color(0xFFF0B256);
}

/// How strongly the accent tints a tonal tile, chip or selected state (about 12 to 18%).
const kAccentTint = 0.16;

/// [accent] at [kAccentTint] over [surface], as one opaque colour (so text contrast can be checked against it).
Color accentTint(Color accent, Color surface, [double strength = kAccentTint]) =>
    Color.alphaBlend(accent.withValues(alpha: strength), surface);

/// 8-point spacing grid. [xs] (4) is the only half step, for icon-to-text gaps and tight labels.
abstract final class Space {
  static const double xs = 4, s = 8, m = 16, l = 24, xl = 32, xxl = 48;
}

/// One corner radius scale: small (inputs, chips, tiles), medium (cards), large (sheets, hero, nav pill).
/// The values follow the user's UI style ([UiStyle]: Rounded 12 / 20 / 28 is the default). The app sets [style]
/// before it builds the theme, and a style change rebuilds everything that reads the theme, so widgets just use
/// these tokens.
abstract final class Radii {
  static UiStyle style = UiStyle.rounded;
  static double get s => style.s;
  static double get m => style.m;
  static double get l => style.l;
  static BorderRadius get small => BorderRadius.all(Radius.circular(s));
  static BorderRadius get medium => BorderRadius.all(Radius.circular(m));
  static BorderRadius get large => BorderRadius.all(Radius.circular(l));
  static BorderRadius get sheetTop => BorderRadius.vertical(top: Radius.circular(l));
}

/// Soft shadows (an offset and a blur, never a hard edge). Light mode only needs a hint; dark mode
/// separates surfaces with tone, so its shadow is darker but rarely visible. Soft UI style lifts things a little
/// more; Crisp keeps them close to the page.
abstract final class Shadows {
  static List<BoxShadow> floating(Brightness b) => switch ((Radii.style, b)) {
        (UiStyle.crisp, Brightness.light) => const [BoxShadow(color: Color(0x143F3D3B), offset: Offset(0, 2), blurRadius: 8)],
        (UiStyle.crisp, Brightness.dark) => const [BoxShadow(color: Color(0x4D000000), offset: Offset(0, 2), blurRadius: 8)],
        (UiStyle.soft, Brightness.light) => const [
            BoxShadow(color: Color(0x1F3F3D3B), offset: Offset(0, 10), blurRadius: 32),
            BoxShadow(color: Color(0x0D3F3D3B), offset: Offset(0, 2), blurRadius: 6),
          ],
        (UiStyle.soft, Brightness.dark) => const [BoxShadow(color: Color(0x73000000), offset: Offset(0, 10), blurRadius: 32)],
        (_, Brightness.light) => const [
            BoxShadow(color: Color(0x1A3F3D3B), offset: Offset(0, 6), blurRadius: 20),
            BoxShadow(color: Color(0x0D3F3D3B), offset: Offset(0, 1), blurRadius: 4),
          ],
        (_, Brightness.dark) => const [BoxShadow(color: Color(0x66000000), offset: Offset(0, 6), blurRadius: 20)],
      };

  /// A lighter one for the navigation dock: it only needs to lift off the page a little.
  static List<BoxShadow> subtle(Brightness b) => switch ((Radii.style, b)) {
        (UiStyle.crisp, Brightness.light) => const [BoxShadow(color: Color(0x0F3F3D3B), offset: Offset(0, 1), blurRadius: 4)],
        (UiStyle.crisp, Brightness.dark) => const [BoxShadow(color: Color(0x33000000), offset: Offset(0, 1), blurRadius: 4)],
        (UiStyle.soft, Brightness.light) => const [BoxShadow(color: Color(0x183F3D3B), offset: Offset(0, 4), blurRadius: 18)],
        (UiStyle.soft, Brightness.dark) => const [BoxShadow(color: Color(0x4D000000), offset: Offset(0, 4), blurRadius: 18)],
        (_, Brightness.light) => const [BoxShadow(color: Color(0x123F3D3B), offset: Offset(0, 2), blurRadius: 12)],
        (_, Brightness.dark) => const [BoxShadow(color: Color(0x40000000), offset: Offset(0, 2), blurRadius: 12)],
      };

  /// The small lift under a switch knob (sun and moon toggle).
  static const knob = [BoxShadow(color: Color(0x33000000), blurRadius: 3, offset: Offset(0, 1))];
}

/// Durations for the few animations (sheets, nav highlight, collapsible areas).
abstract final class Motion {
  static const short = Duration(milliseconds: 150);
  static const medium = Duration(milliseconds: 250);
  static const curve = Curves.easeOutCubic;
}

/// Status bar and Android navigation bar over [background]: both transparent, with dark icons on a light
/// background and light icons on a dark one. App bars use it (see the theme) and so do the tabs (SystemBars).
SystemUiOverlayStyle systemBarsOver(Color background) {
  final icons = ThemeData.estimateBrightnessForColor(background) == Brightness.light ? Brightness.dark : Brightness.light;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: icons,
    statusBarBrightness: icons == Brightness.dark ? Brightness.light : Brightness.dark, // iOS names it the other way
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: icons,
    systemNavigationBarContrastEnforced: false,
  );
}

/// Amounts use tabular figures so the digits line up in lists and don't jump while typing.
TextStyle? money(TextStyle? s) => s?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

/// Colours that are not Material roles: the hero header, the brand fill (main button, Scan button) and coin.
/// They differ per accent: yellow gets the brand gradient; the other accents get their own soft containers.
@immutable
class BrandColors extends ThemeExtension<BrandColors> {
  final List<Color> hero; // gradient of the Ledger header
  final Color onHero; // text on the hero (4.5:1 on both ends of the gradient)
  final Color onHeroMuted; // secondary text on the hero ("9 receipts", "Budget RM 500.00"), also 4.5:1
  final Color heroNumber; // the big month total
  final Color fill, onFill; // the one primary button per screen, the Scan button
  final Color coin;

  /// Tonal tiles, chips and selected states: the accent as a light tint over the surface, with [onTint] (INK) on it.
  final Color tint, onTint;

  /// Status colours (text-safe on the surface): good (on track, spending down) and warn (getting close).
  /// Bad is the scheme's error colour.
  final Color good, warn;
  const BrandColors(
      {required this.hero,
      required this.onHero,
      Color? onHeroMuted,
      required this.heroNumber,
      required this.fill,
      required this.onFill,
      required this.coin,
      this.tint = KeihiColors.paleYellow,
      this.onTint = KeihiColors.ink,
      this.good = KeihiColors.goodLight,
      this.warn = KeihiColors.warnLight})
      : onHeroMuted = onHeroMuted ?? onHero;

  @override
  BrandColors copyWith(
          {List<Color>? hero,
          Color? onHero,
          Color? onHeroMuted,
          Color? heroNumber,
          Color? fill,
          Color? onFill,
          Color? coin,
          Color? tint,
          Color? onTint,
          Color? good,
          Color? warn}) =>
      BrandColors(
          hero: hero ?? this.hero,
          onHero: onHero ?? this.onHero,
          onHeroMuted: onHeroMuted ?? this.onHeroMuted,
          heroNumber: heroNumber ?? this.heroNumber,
          fill: fill ?? this.fill,
          onFill: onFill ?? this.onFill,
          coin: coin ?? this.coin,
          tint: tint ?? this.tint,
          onTint: onTint ?? this.onTint,
          good: good ?? this.good,
          warn: warn ?? this.warn);

  @override
  BrandColors lerp(BrandColors? other, double t) {
    if (other == null) return this;
    return BrandColors(
      hero: [for (var i = 0; i < hero.length; i++) Color.lerp(hero[i], other.hero[i], t)!],
      onHero: Color.lerp(onHero, other.onHero, t)!,
      onHeroMuted: Color.lerp(onHeroMuted, other.onHeroMuted, t)!,
      heroNumber: Color.lerp(heroNumber, other.heroNumber, t)!,
      fill: Color.lerp(fill, other.fill, t)!,
      onFill: Color.lerp(onFill, other.onFill, t)!,
      coin: Color.lerp(coin, other.coin, t)!,
      tint: Color.lerp(tint, other.tint, t)!,
      onTint: Color.lerp(onTint, other.onTint, t)!,
      good: Color.lerp(good, other.good, t)!,
      warn: Color.lerp(warn, other.warn, t)!,
    );
  }

  // Value equality, so two themes built from the same accent are equal and MaterialApp does not animate between them.
  @override
  bool operator ==(Object other) =>
      other is BrandColors &&
      listEquals(other.hero, hero) &&
      other.onHero == onHero &&
      other.onHeroMuted == onHeroMuted &&
      other.heroNumber == heroNumber &&
      other.fill == fill &&
      other.onFill == onFill &&
      other.coin == coin &&
      other.tint == tint &&
      other.onTint == onTint &&
      other.good == good &&
      other.warn == warn;

  @override
  int get hashCode => Object.hash(Object.hashAll(hero), onHero, onHeroMuted, heroNumber, fill, onFill, coin, tint, onTint, good, warn);
}

extension BrandColorsOf on BuildContext {
  BrandColors get brand => Theme.of(this).extension<BrandColors>()!;
}

/// The colour scheme for [accent] (one of kThemeColors). Every accent shares the warm off-white / charcoal
/// neutrals (SURFACE and INK); the accent only sets primary and the tint. Secondary containers (selected chips, the
/// nav indicator, tonal buttons) are the accent tint with INK on it, and the tertiary roles are the amber status
/// colour, so no stray seed hue (lavender, indigo, green) shows up next to the accent.
ColorScheme keihiScheme(Color accent, Brightness b) {
  final light = b == Brightness.light;
  final brand = accent.toARGB32() == KeihiColors.yellow.toARGB32();
  var cs = ColorScheme.fromSeed(seedColor: accent, brightness: b);
  cs = light
      ? cs.copyWith(
          surface: KeihiColors.offWhite,
          onSurface: KeihiColors.charcoal, // 10.6:1
          onSurfaceVariant: const Color(0xFF6B6660), // 5.6:1 on surface, 4.8:1 on the highest container
          surfaceContainerLowest: Colors.white,
          surfaceContainerLow: const Color(0xFFF8F7F3),
          surfaceContainer: const Color(0xFFF4F2ED),
          surfaceContainerHigh: const Color(0xFFEEECE6),
          surfaceContainerHighest: const Color(0xFFE8E5DE),
          outline: const Color(0xFF8C877F), // 3.5:1, enough for borders and controls
          outlineVariant: const Color(0xFFDCD8D0),
          inverseSurface: KeihiColors.charcoal,
          onInverseSurface: KeihiColors.offWhite,
          secondaryContainer: accentTint(accent, KeihiColors.surface),
          onSecondaryContainer: KeihiColors.ink,
          tertiary: KeihiColors.warnLight,
          onTertiary: Colors.white,
          tertiaryContainer: accentTint(KeihiColors.warnLight, KeihiColors.surface),
          onTertiaryContainer: KeihiColors.ink,
        )
      : cs.copyWith(
          surface: KeihiColors.surfaceDark,
          onSurface: KeihiColors.cream, // 14.3:1
          onSurfaceVariant: const Color(0xFFC2BDB5), // 9.2:1
          surfaceContainerLowest: const Color(0xFF161514),
          surfaceContainerLow: const Color(0xFF232221),
          surfaceContainer: const Color(0xFF2B2A28),
          surfaceContainerHigh: const Color(0xFF343230),
          surfaceContainerHighest: KeihiColors.charcoal,
          outline: const Color(0xFF8C877F),
          outlineVariant: const Color(0xFF4A4744),
          inverseSurface: KeihiColors.cream,
          onInverseSurface: const Color(0xFF2B2A28),
          secondaryContainer: accentTint(accent, KeihiColors.surfaceDark, 0.22),
          onSecondaryContainer: KeihiColors.cream,
          tertiary: KeihiColors.warnDark,
          onTertiary: KeihiColors.ink,
          tertiaryContainer: accentTint(KeihiColors.warnDark, KeihiColors.surfaceDark, 0.22),
          onTertiaryContainer: KeihiColors.cream,
        );
  if (!brand) return cs;
  return light
      ? cs.copyWith(
          primary: KeihiColors.amberInk,
          onPrimary: Colors.white,
          primaryContainer: KeihiColors.yellow,
          onPrimaryContainer: KeihiColors.charcoal,
        )
      : cs.copyWith(primary: KeihiColors.yellow, onPrimary: KeihiColors.charcoal); // 11.1:1 on the dark surface
}

BrandColors _brandColors(Color accent, ColorScheme cs) {
  final light = cs.brightness == Brightness.light;
  final b = _heroAndFill(accent, cs);
  // Every text on the header reaches 4.5:1 against both ends of its gradient (INK-based on light headers).
  final onHero = readableOn(b.hero, b.onHero);
  return b.copyWith(
      onHero: onHero,
      onHeroMuted: mutedOn(b.hero, onHero),
      heroNumber: readableOn(b.hero, b.heroNumber),
      tint: cs.secondaryContainer,
      onTint: cs.onSecondaryContainer,
      good: light ? KeihiColors.goodLight : KeihiColors.goodDark,
      warn: light ? KeihiColors.warnLight : KeihiColors.warnDark);
}

BrandColors _heroAndFill(Color accent, ColorScheme cs) {
  final brand = accent.toARGB32() == KeihiColors.yellow.toARGB32();
  final light = cs.brightness == Brightness.light;
  if (brand && light) {
    return const BrandColors(
        hero: [KeihiColors.yellowLight, KeihiColors.yellowDeep],
        onHero: KeihiColors.charcoal,
        heroNumber: KeihiColors.charcoal,
        fill: KeihiColors.yellow,
        onFill: KeihiColors.charcoal,
        coin: KeihiColors.coin);
  }
  if (brand) {
    // Dark mode: a charcoal header with the total in yellow, instead of a glaring yellow block.
    return BrandColors(
        hero: [cs.surfaceContainerHigh, cs.surfaceContainer],
        onHero: cs.onSurface,
        heroNumber: KeihiColors.yellow,
        fill: KeihiColors.yellow,
        onFill: KeihiColors.charcoal,
        coin: KeihiColors.coin);
  }
  return BrandColors(
      hero: [cs.primaryContainer, Color.lerp(cs.primaryContainer, cs.tertiaryContainer, 0.5)!],
      onHero: cs.onPrimaryContainer,
      heroNumber: cs.onPrimaryContainer,
      fill: cs.primary,
      onFill: cs.onPrimary,
      coin: KeihiColors.coin);
}

/// Material 3 type scale in Figtree. Headings are heavier than Material's defaults so the hierarchy reads at a
/// glance; sizes stay in sp so they follow the system font size.
TextTheme _textTheme(TextTheme base) => base
    .copyWith(
      displayLarge: base.displayLarge?.copyWith(fontWeight: FontWeight.w800),
      displayMedium: base.displayMedium?.copyWith(fontWeight: FontWeight.w800),
      displaySmall: base.displaySmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5),
      headlineLarge: base.headlineLarge?.copyWith(fontWeight: FontWeight.w700),
      headlineMedium: base.headlineMedium?.copyWith(fontWeight: FontWeight.w700),
      headlineSmall: base.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
      titleLarge: base.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      titleMedium: base.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      titleSmall: base.titleSmall?.copyWith(fontWeight: FontWeight.w600),
      labelLarge: base.labelLarge?.copyWith(fontWeight: FontWeight.w600),
      labelMedium: base.labelMedium?.copyWith(fontWeight: FontWeight.w600),
      labelSmall: base.labelSmall?.copyWith(fontWeight: FontWeight.w600),
    )
    .apply(fontFamily: 'Figtree');

/// The whole app theme for [accent] (from kThemeColors) in light or dark, in the current UI style
/// ([Radii.style]): Rounded is the look described in docs/design.md; Soft has larger corners and cards lifted by a
/// soft shadow instead of a border; Crisp has small corners, a firmer border and buttons with corners, not pills.
ThemeData keihiTheme(Color accent, Brightness b) {
  final style = Radii.style;
  final cs = keihiScheme(accent, b);
  final brand = _brandColors(accent, cs);
  final base = ThemeData(colorScheme: cs, useMaterial3: true, fontFamily: 'Figtree');
  final tt = _textTheme(base.textTheme);
  final OutlinedBorder pill = style == UiStyle.crisp ? RoundedRectangleBorder(borderRadius: Radii.small) : const StadiumBorder();
  const minButton = Size(64, 48);
  return base.copyWith(
    textTheme: tt,
    scaffoldBackgroundColor: cs.surface,
    // Same transitions as before, but a page being pushed is opaque (see OpaquePageTransitionsBuilder).
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: OpaquePageTransitionsBuilder(PredictiveBackPageTransitionsBuilder()),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
    }),
    extensions: [brand],
    appBarTheme: AppBarTheme(
      backgroundColor: cs.surface,
      foregroundColor: cs.onSurface,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      titleTextStyle: tt.titleLarge?.copyWith(color: cs.onSurface),
      systemOverlayStyle: systemBarsOver(cs.surface),
    ),
    cardTheme: CardThemeData(
      color: cs.surfaceContainerLow,
      elevation: style == UiStyle.soft ? 2 : 0,
      shadowColor: style == UiStyle.soft ? Shadows.subtle(b).first.color : null,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
          borderRadius: Radii.medium,
          side: switch (style) {
            UiStyle.soft => BorderSide.none,
            UiStyle.crisp => BorderSide(color: cs.outlineVariant),
            UiStyle.rounded => BorderSide(color: cs.outlineVariant.withValues(alpha: 0.6)),
          }),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: brand.fill,
        foregroundColor: brand.onFill,
        minimumSize: minButton,
        padding: const EdgeInsets.symmetric(horizontal: Space.l),
        shape: pill,
        textStyle: tt.labelLarge?.copyWith(fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: minButton,
        padding: const EdgeInsets.symmetric(horizontal: Space.l),
        shape: pill,
        foregroundColor: cs.onSurface,
        side: BorderSide(color: cs.outline),
        textStyle: tt.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      // Links ("See all", "Cancel") are INK with a heavier weight, never accent-coloured text on the surface.
      style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: pill,
          foregroundColor: cs.onSurface,
          textStyle: tt.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: brand.fill,
      foregroundColor: brand.onFill,
      shape: pill,
      elevation: 2,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: cs.surfaceContainerLowest,
      border: OutlineInputBorder(borderRadius: Radii.small),
      enabledBorder: OutlineInputBorder(borderRadius: Radii.small, borderSide: BorderSide(color: cs.outline)),
      focusedBorder: OutlineInputBorder(borderRadius: Radii.small, borderSide: BorderSide(color: cs.primary, width: 2)),
    ),
    // Chips are tonal: a selected chip is the accent tint with a ring, its text stays INK.
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: Radii.small),
      side: _ChipSide(ring: cs.primary, rest: cs.outlineVariant),
      selectedColor: cs.secondaryContainer,
      checkmarkColor: cs.onSecondaryContainer,
      labelStyle: tt.labelLarge?.copyWith(color: cs.onSurface),
    ),
    listTileTheme: ListTileThemeData(iconColor: cs.onSurfaceVariant, minTileHeight: 56),
    dividerTheme: DividerThemeData(color: cs.outlineVariant, thickness: 1, space: 1),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: _isLight(b) ? cs.surface : cs.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: cs.outline,
      shape: RoundedRectangleBorder(borderRadius: Radii.sheetTop),
      clipBehavior: Clip.antiAlias,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: _isLight(b) ? cs.surface : cs.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: Radii.large),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: Radii.small),
      backgroundColor: cs.inverseSurface,
      contentTextStyle: tt.bodyMedium?.copyWith(color: cs.onInverseSurface),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(linearTrackColor: cs.surfaceContainerHighest),
  );
}

bool _isLight(Brightness b) => b == Brightness.light;

/// A chip's border: a ring in [ring] when selected, a hairline in [rest] otherwise. A class with value equality
/// (not a closure), so two themes built from the same colours are equal and MaterialApp does not animate between them.
class _ChipSide extends WidgetStateBorderSide {
  final Color ring, rest;
  const _ChipSide({required this.ring, required this.rest});

  @override
  BorderSide? resolve(Set<WidgetState> states) =>
      states.contains(WidgetState.selected) ? BorderSide(color: ring, width: 1.5) : BorderSide(color: rest);

  @override
  bool operator ==(Object other) => other is _ChipSide && other.ring == ring && other.rest == rest;

  @override
  int get hashCode => Object.hash(ring, rest);
}
