// The user's appearance settings (mode, colour, text size, UI style), read from the profile with safe defaults, and a live preview for the Appearance screen.
import 'package:flutter/material.dart';
import '../models/constants.dart';

/// Shape and depth of the whole app. Stored as `uiStyle` in the profile; missing or unknown means [rounded].
/// The theme tokens ([Radii] and [Shadows] in keihi_theme.dart) follow it, so widgets don't change.
enum UiStyle {
  rounded('Rounded', s: 12, m: 20, l: 28),
  soft('Soft', s: 16, m: 26, l: 34),
  crisp('Crisp', s: 6, m: 10, l: 16);

  final String label;
  final double s, m, l; // small (inputs, chips, tiles), medium (cards), large (sheets, dialogs)
  const UiStyle(this.label, {required this.s, required this.m, required this.l});

  static UiStyle of(Object? v) => values.firstWhere((e) => e.name == v, orElse: () => rounded);
}

/// Text size on top of the phone's own font size. Stored as `textScale` in the profile; missing or unknown
/// means [normal] ("Default").
enum TextSize {
  small('Small', 0.9),
  normal('Default', 1.0),
  large('Large', 1.15),
  extraLarge('Extra large', 1.3);

  final String label;
  final double factor;
  const TextSize(this.label, this.factor);

  static TextSize of(Object? v) => values.firstWhere((e) => e.name == v, orElse: () => normal);
}

/// The phone's text scaler times the user's [TextSize]: the phone setting still counts, Keihi adds its own step.
class KeihiTextScaler extends TextScaler {
  final TextScaler base;
  final double factor;
  const KeihiTextScaler(this.base, this.factor);

  @override
  double scale(double fontSize) => base.scale(fontSize) * factor;

  @override
  // ignore: deprecated_member_use
  double get textScaleFactor => base.textScaleFactor * factor;

  @override
  bool operator ==(Object other) => other is KeihiTextScaler && other.base == base && other.factor == factor;

  @override
  int get hashCode => Object.hash(base, factor);
}

/// Everything the Appearance screen changes. Read from and saved to the existing profile fields
/// (`themeMode`, `themeColor`) and the two optional new ones (`textScale`, `uiStyle`).
@immutable
class AppearanceSettings {
  final ThemeMode mode;
  final String color; // a key of kThemeColors
  final TextSize textSize;
  final UiStyle style;
  const AppearanceSettings(
      {this.mode = ThemeMode.system,
      this.color = kDefaultThemeColor,
      this.textSize = TextSize.normal,
      this.style = UiStyle.rounded});

  /// Missing or unknown values fall back to the defaults, so older profiles look exactly as before.
  factory AppearanceSettings.fromProfile(Map<String, dynamic>? p) => AppearanceSettings(
        mode: themeModeOf(p?['themeMode']),
        color: kThemeColors.containsKey(p?['themeColor']) ? p!['themeColor'] as String : kDefaultThemeColor,
        textSize: TextSize.of(p?['textScale']),
        style: UiStyle.of(p?['uiStyle']),
      );

  Map<String, dynamic> toProfile() =>
      {'themeMode': mode.name, 'themeColor': color, 'textScale': textSize.name, 'uiStyle': style.name};

  Color get accent => kThemeColors[color] ?? kThemeColors[kDefaultThemeColor]!;

  AppearanceSettings copyWith({ThemeMode? mode, String? color, TextSize? textSize, UiStyle? style}) =>
      AppearanceSettings(
          mode: mode ?? this.mode,
          color: color ?? this.color,
          textSize: textSize ?? this.textSize,
          style: style ?? this.style);

  /// "Indigo · Default text · Rounded", for the Settings row.
  String get summary => '$color · ${textSize.label} text · ${style.label}';

  /// What differs from [saved], one line each, e.g. "Theme color: Indigo to Pink".
  List<String> changesFrom(AppearanceSettings saved) => [
        if (mode != saved.mode) 'Mode: ${modeLabel(saved.mode)} to ${modeLabel(mode)}',
        if (color != saved.color) 'Theme color: ${saved.color} to $color',
        if (textSize != saved.textSize) 'Text size: ${saved.textSize.label} to ${textSize.label}',
        if (style != saved.style) 'UI style: ${saved.style.label} to ${style.label}',
      ];

  static String modeLabel(ThemeMode m) => switch (m) {
        ThemeMode.system => 'Match phone',
        ThemeMode.light => 'Light',
        ThemeMode.dark => 'Dark',
      };

  @override
  bool operator ==(Object other) =>
      other is AppearanceSettings &&
      other.mode == mode &&
      other.color == color &&
      other.textSize == textSize &&
      other.style == style;

  @override
  int get hashCode => Object.hash(mode, color, textSize, style);
}

/// While the Appearance screen has unsaved changes, they are previewed app-wide through this; null shows the
/// saved settings. Only the Appearance screen sets it, and it clears it when it closes.
final appearancePreview = ValueNotifier<AppearanceSettings?>(null);
