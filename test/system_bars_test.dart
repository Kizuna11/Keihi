// Tests for the status and navigation bar style: dark icons over light backgrounds (the Ledger header in every
// accent included), light icons in dark mode, and both bars transparent.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/constants.dart';
import 'package:keihi/theme/keihi_theme.dart';

void main() {
  test('every accent, light and dark: icons contrast with the page and with the Ledger header', () {
    for (final accent in kThemeColors.entries) {
      for (final b in Brightness.values) {
        final theme = keihiTheme(accent.value, b);
        final want = b == Brightness.light ? Brightness.dark : Brightness.light;
        final page = systemBarsOver(theme.scaffoldBackgroundColor);
        final header = systemBarsOver(theme.extension<BrandColors>()!.hero.first);
        final where = '${accent.key}, $b';
        expect(page.statusBarIconBrightness, want, reason: where);
        expect(header.statusBarIconBrightness, want, reason: '$where (Ledger header)');
        expect(theme.appBarTheme.systemOverlayStyle?.statusBarIconBrightness, want, reason: '$where (app bars)');
        expect(page.statusBarColor, Colors.transparent);
        expect(page.systemNavigationBarColor, Colors.transparent);
      }
    }
  });

  test('icons follow the colour under them', () {
    expect(systemBarsOver(Colors.white).statusBarIconBrightness, Brightness.dark);
    expect(systemBarsOver(Colors.black).statusBarIconBrightness, Brightness.light);
    expect(systemBarsOver(Colors.black).systemNavigationBarIconBrightness, Brightness.light);
    expect(systemBarsOver(Colors.white), isA<SystemUiOverlayStyle>());
  });
}
