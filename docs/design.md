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
The floating navigation sets each tab page's `MediaQuery.padding.bottom` to its own height (the shell uses
`extendBody`), and pages add that to their bottom padding so the last item can always scroll clear of it.
`Space.navClearance` (96) is the extra room the Ledger keeps for its Add expense button.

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

## Before and after: look and layout pass (branch design/look-and-layout)

| Screen | Before | After | Why |
|---|---|---|---|
| Whole app | Roboto, teal seed colour, Material defaults, sizes and radii set by hand on each screen | Figtree, yellow brand accent by default, one theme file with tokens; every accent still works | The app matches its icon, and the look is the same on every screen |
| Ledger | Greeting, month bar, then seven cards of the same weight; daily chart at the very bottom | Brand-gradient header with greeting, month picker and the **month total first** (large, tabular figures) with the budget bar; the rest on a rounded sheet over the header: stats, recent transactions, daily chart, categories, tax relief | The number people open the app for comes first; related numbers are grouped |
| Navigation | Standard bottom bar | Floating rounded pill with a larger raised Scan button in the centre; pages pad their bottom so nothing hides behind it | Scan is the main job of the app, so it gets the biggest target |
| Review | Up to five banners before the first field; four same-looking fields; number checks below the note; Save at the end of a long scroll | Photo, then the **total as a large editable number**, then grouped cards (store and date, payment method, category, items, tax relief); notices, AI source, AI feedback and number checks in one **Checks** area that opens when something needs a look; Save pinned at the bottom | The value most likely to be wrong is the most visible, warnings are in one place, and Save is always in reach |
| Dialogs | Centred alert dialogs | Bottom sheets with a drag handle, rounded top, a light blur and dim behind, buttons stacked full-width (main action first) and always in view, a light haptic on confirm; delete/forget in the error colour; Add expense opens in a tall sheet | Easier to reach with one thumb, and it fits large text and the keyboard |
| Login | Generic receipt icon in a circle | The real app icon, the Keihi wordmark and tagline; form at most 480 dp wide | First impression matches the icon on the home screen |
| Transactions | Total in a pale primary card | Total card in the Ledger header's colours | A total looks the same everywhere |
| Profile | 40 dp colour swatches with a white check (unreadable on yellow); red Delete account in a fixed colour | 48 dp swatches, dark check on light colours, selected state for screen readers; Delete account in the theme's error colour | Touch targets and contrast rules |

Behaviour, data, validation and every label, warning, button and setting are unchanged. The one addition is
a "Yellow" choice in the colour picker, which is now the default.
