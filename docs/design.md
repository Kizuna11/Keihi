# Keihi design tokens

All tokens live in one file, `lib/theme/keihi_theme.dart`. Screens use these tokens instead of
hard-coded colours, sizes or radii.

## Brand colours

| Token | Value | Use | Why |
|---|---|---|---|
| `KeihiColors.yellow` | #FDC93A | Default accent, main button, Scan button | The app icon's background, so the app and its icon read as one product |
| `yellowLight` → `yellowDeep` | #FFE45A → #FDB92A | Ledger header gradient | A soft gradient adds depth without a second colour |
| `charcoal` | #3F3D3B | Text on yellow, light-mode text | The icon's outline colour. 7.0:1 on yellow, 10.6:1 on off-white |
| `offWhite` | #FDFDFB | Light background | Warmer and calmer than pure white |
| `coin` | #F7B500 | Tax relief highlights (fill only) | Money and saving. Too light for text, so it is never used for text |
| `amberInk` | #7A5A00 | "Accent" text and icons with the yellow accent | Yellow text on white is only 1.5:1. This amber is 6.3:1 |

### Colour schemes
- `keihiScheme(accent, brightness)` builds a Material 3 `ColorScheme` from the accent. **Every accent
  shares the same warm neutrals** (off-white in light mode, charcoal in dark mode), so the app looks like
  Keihi whichever accent the user picks.
- With the yellow accent, light mode uses amber for `primary` (text and icons) and yellow for
  `primaryContainer`, the main button and the Scan button. Dark mode uses yellow for `primary` (11.1:1 on
  the dark surface).
- `BrandColors` (a `ThemeExtension`, read with `context.brand`) holds what Material has no role for: the
  header gradient and its text colours, the brand fill (one primary button per screen) and coin gold.
  Other accents use their own `primaryContainer` gradient and `primary` fill.
- Dark mode uses a charcoal header with the total in yellow, instead of a large bright yellow block.

| Neutral | Light | Dark |
|---|---|---|
| surface | #FDFDFB | #1C1B1A |
| surfaceContainerLow (cards) | #F8F7F3 | #232221 |
| surfaceContainer | #F4F2ED | #2B2A28 |
| surfaceContainerHigh | #EEECE6 | #343230 |
| surfaceContainerHighest | #E8E5DE | #3F3D3B |
| onSurface | #3F3D3B (10.6:1) | #EDEAE4 (14.3:1) |
| onSurfaceVariant | #6B6660 (≥4.8:1) | #C2BDB5 (≥7.6:1) |
| outline / outlineVariant | #8C877F / #DCD8D0 | #8C877F / #4A4744 |

`test/theme_test.dart` checks these contrast pairs for **every accent in light and dark**: body text,
muted text, accent text, the main button, the header and selected chips are all at least 4.5:1 (the
header total, which is large text, at least 3:1).

## Typography
- **Figtree** (SIL Open Font License 1.1, `assets/fonts/OFL.txt`), weights 400, 500, 600, 700 and 800,
  bundled as assets, so there is no runtime download. It is friendly, like the winking-face icon, but still
  calm and clear for money. It has tabular figures, which `money()` turns on so amounts line up and don't
  jump while typing.
- The Material 3 type scale (display / headline / title / body / label), with heavier headings
  (display 800, headline and titleLarge 700, other titles and labels 600) so the hierarchy is clear at
  a glance. Sizes are in sp, so text follows the system font size.

## Spacing: 8-point grid
`Space.xs 4 · s 8 · m 16 · l 24 · xl 32 · xxl 48`. 4 is the only half step (icon-to-text gaps).
`Space.navClearance` (96) is the bottom padding on scrolling pages, so the floating navigation never covers
the last item (the system navigation inset is added on top).

## Corner radii: one scale
`Radii.s 12` (inputs, chips, tiles) · `Radii.m 20` (cards) · `Radii.l 28` (sheets, header sheet, navigation
pill, dialogs). Buttons are pills (fully rounded), with a minimum height of 48 dp.

## Shadows and motion
- `Shadows.floating`: an offset and a soft blur (never a hard edge), only on things that float (the
  navigation pill, sheets). Cards use tone and a hairline border instead of a shadow (Material 3 tonal
  elevation).
- `Motion.short 150 ms`, `Motion.medium 250 ms` with an ease-out curve, for sheets, the navigation
  highlight and collapsible areas.

## Accessibility rules
- Touch targets are at least 48 × 48 dp (button minimum sizes are set in the theme).
- Everything must work at the largest system font size: amounts use `FittedBox` to shrink instead of
  being cut off, and text wraps instead of being clipped.
- Every screen must work in light and dark mode and with every accent in `kThemeColors`.
