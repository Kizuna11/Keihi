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
Every scrolling tab page pads its bottom with `navBottomInset(context)` (in `widgets/floating_nav.dart`): the
navigation's height with the system inset under it, plus a 16 dp gap, worked out from the navigation's own sizes.
Inside the shell (`extendBody`) the page's `padding.bottom` already is that height, so the helper never adds the
two together.

## Corner radii: one scale
`Radii.s 12` (inputs, chips, tiles) · `Radii.m 20` (cards) · `Radii.l 28` (sheets, header sheet, navigation
pill, dialogs). Buttons are pills (fully rounded), with a minimum height of 48 dp. These are the values of the
default UI style, Rounded; the user's UI style can change them (see Profile and Settings).

## Shadows and motion
- `Shadows.floating`: an offset and a soft blur (never a hard edge), only on things that float (sheets).
  `Shadows.subtle` (2 dp offset, 12 dp blur) is the lighter one for the navigation dock. Cards use tone and a hairline border instead of a shadow (Material 3 tonal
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

## Motion

| What | Duration | With "reduce animations" on |
|---|---|---|
| Sheets, nav highlight, fades between states, button morph | 150–250 ms (`Motion.short` / `Motion.medium`) | Instant |
| Mascot changing expression | 250 ms blend | Instant |
| Mascot blink | 160 ms, every 4 s (a timer starts it, so nothing redraws in between) | Off |
| Mascot reading (eyes left and right) | 1.8 s loop, only while a receipt is read | Eyes still, looking down |
| Cold-start intro | At most 1.5 s, gone as soon as the app is ready (not before 0.8 s) | Still picture, gone when ready |
| Count-up of a total, budget ring | 600 ms | Final value at once |
| Save coin | 900 ms, after the save has started | No coin; the mascot is still happy for a moment |
| Staggered list entrance | First 8 rows, 40 ms apart, 250 ms each, once per list | Rows show at once |
| Press-scale | 120 ms | Off |
| Skeleton pulse, scan button halo | 900 ms / 2.4 s loops | Still |

Screen readers always hear the final amount of a count-up, and the mascot and coin are decorative (skipped).

## Before and after: polish pass (branch design/polish)

| Screen | Before | After | Why |
|---|---|---|---|
| Empty states, errors, scanning | Plain text | The mascot (the icon's winking face, drawn in code) with the same text | A friendly face where the app is waiting or something went wrong |
| Tax relief | One long list | Swipeable cards with a progress ring per relief, how much is left or over the limit, and its items; a button switches back to the plain list | One relief at a time is easier to read; the list stays for comparing |
| Daily chart | Plain bars, amount only while pressed | Today (or the busiest day) highlighted, tap a bar to keep its amount showing, brand colours | The day that matters stands out |
| Category colours | Material defaults, some too light | One shared palette, each at least 3:1 on light and dark | The same category looks the same everywhere and is readable |
| Ledger first load | Spinner | The Ledger's shape in grey with a gentle pulse, then a fade to the numbers | Feels faster; nothing jumps when data arrives |
| App start | White screen | Native splash: the icon's face on the brand yellow | No white flash before the app |

## Before and after: delight pass (branch design/delight)

| Screen | Before | After | Why |
|---|---|---|---|
| Mascot | Four still faces | Seven expressions (idle, wink, happy, reading, worried, hiding, sleepy) that blend into each other | It can react to what is happening |
| Cold start | Native splash, then the first screen | Then a short intro: the mascot pops in, blinks and winks, the wordmark fades in; at most 1.5 s, skipped as soon as the app is ready, a tap skips it | A memorable first second without slowing the start |
| Login | Icon, name, tagline and the form | Curved yellow header with the mascot: it reads along with the email, hides its eyes for the password (peeks when shown), looks worried with a short shake on an error, winks on success. The button shrinks into a spinner, then a check, while the app fades in | Feedback you can see at a glance; the same error texts and links |
| First run | Straight into the Ledger | Three swipeable intro pages (Scan, AI reads it, Track and claim tax relief) with Skip and Get started, shown once per account (`onboardingDone` on the profile); "Show intro again" in Profile | New users learn the three steps in seconds |
| Ledger | Greeting, total, bar for the budget | Small mascot in the greeting, the total counts up, a budget ring with the percentage used, and quick tiles: Scan, Add expense, Tax relief, All transactions | The month at a glance; the main jobs one tap away |
| Scan | Icon in a circle and three option cards | A large round Scan button with a soft halo; the busy screen shows the mascot reading and three steps (reading the text, understanding with AI, checking the numbers) | The main action is unmissable; waiting shows progress |
| Save | Saved message | The icon's gold coin pops up from Save, flies to the month total (or the Ledger tab) and drops in; the total counts up, a light haptic, the mascot is happy for a moment | Saving feels rewarding; it never delays saving or leaving the page |
| Profile | Photo, email, sections of plain rows | Name under the photo, a stats row (receipts this month, tax relief items this year, tracked this month), quick tiles, rows with icon tiles, subtitles and chevrons | The account at a glance |
| Appearance | System / Light / Dark segmented button | Three cards with small live previews in the current colour (System is half light, half dark) | You can see the result before choosing |
| Lists | Appear at once; loading spinners | First rows come in one after another; fades between loading, empty and loaded; buttons and cards shrink slightly while pressed; a row's amount flies into its Total field | Smooth, physical feedback |

Behaviour, data and every existing label, warning and setting are unchanged. The only data addition is the
optional `onboardingDone` field on the user's profile (missing means the intro has not been shown).

## UI polish (branch fix/ui-polish)

| Where | Before | After | Why |
|---|---|---|---|
| Navigation | A dark shape in the Scan button's colour stuck out at the bottom right of the pill | Gone. It was the Ledger's floating Add expense button: the Ledger's own Scaffold placed it at the bottom right without knowing about the floating navigation, so it sat behind the pill and only its end showed. Add expense is the Ledger's quick tile (and the home-screen shortcut) | A stray shape looks like a bug |
| Navigation | The Scan label sat a pixel off the others and the raised circle covered part of it | All three labels bottom-aligned on one baseline; the circle's raise is worked out from the label position, so it ends above the label; the Scan label is tappable too | Labels line up and read fully |
| Navigation | 64 dp pill, 64 dp circle, the floating shadow | 60 dp pill with less padding, 60 dp circle with its ring, `Shadows.subtle`; total height still 84 dp | A lighter dock |
| Tab pages | Each page added its own bottom number (96 + inset, 20 + inset, 16 + inset) | `navBottomInset` on Ledger, Scan and Profile | One rule; the last card and the last scan tip clear the dock |
| Status bar | Only the Ledger set it, with presets that also painted the Android navigation bar black or white | `systemBarsOver(colour)`: dark icons over light backgrounds (the Ledger header in every accent included), light in dark mode, both bars transparent; `SystemBars` on each tab, the same style for every app bar | Readable icons on every screen |
| Page transitions | Android's transition fades a pushed page in from transparent, so the old page showed through | `OpaquePageTransitionsBuilder` wraps it: same animation, timing and predictive back, with the scaffold colour behind a page while it is pushed (clear while it is popped) | No ghosting between Ledger, Transactions, Tax relief and Profile pages |
| Ledger | Quick tiles: Scan, Add expense, Tax relief, All transactions | Budget (opens Profile, where the budget is set), Add expense, Tax relief, All transactions | Scan is already in the dock; four tiles, four places |
| Ledger | Today and Last 7 days had look-alike icons | Today uses `today_outlined` | Tells them apart at a glance |
| Lists | Store names as typed or read ("TESCO   EXTRA") | Shown tidied (`displayMerchant`: spacing, title case, abbreviations such as KFC and SDN. BHD. kept); long press on a row edits the store name | Cleaner lists; the saved name, learned stores and AI input are unchanged |
| Month bar | A grey circle could stay on an arrow after a tap | Highlight only while pressed | No leftover state |
| Scan | Choose from gallery opened the document scanner | Opens the photo picker straight away; the subtitle says so | It does what it says |
| Profile | Learned stores, Privacy and the intro each had two ways in | Quick row: Learned stores and Tax relief; Privacy and Show intro again under Account | One clear way in to each place |
| Profile | AI feedback counts (model names and thumbs) shown to everyone | Debug builds only; the thumbs are still asked on the review screen and saved with each receipt | Debug information stays out of the app people use |
| Profile | Outlined Name and Monthly budget fields | Soft filled fields (`softFieldDecoration`, 14 dp corners, no outline at rest, an accent outline on focus), RM always in front of the budget | Calmer form that matches the cards |

Behaviour, data, validation, OCR and AI are unchanged.

## Profile and Settings (branch design/profile-settings)

Profile is now about the person: who they are, this month and what Keihi has learned. Everything you set lives in a
separate Settings screen behind the gear. Each place has exactly one way in.

| Screen | Before | After | Why |
|---|---|---|---|
| Profile | Photo header, stats tiles, quick row, Details form, Categories, Appearance cards, Account rows (and the AI feedback counts in debug builds) | Back arrow (to the Ledger), centred title, gear. A large avatar (photo, initial, or the mascot) inside a thin arc of this month's budget used (the Ledger ring's numbers), the name in bold, "@handle · Keihi user". One soft stats card: receipts this month, tax relief items this year, total tracked this month. **What Keihi has learned**: chips for learned stores (store → category), top categories this year and tax relief found, at most 8 per group with "+N more", "See all" to Learned stores, and the sleepy mascot when there is nothing yet | The page tells you something about yourself instead of being a settings list |
| Edit details | The Details card on Profile | A sheet from the avatar or name (also Settings > Budget and currency, and the Ledger's Budget tile and "Set a monthly budget", with the cursor in the budget): photo, Name and Monthly budget in the soft filled fields, RM always in front. Same saving: the name trimmed, the budget as a number or no budget | One thumb-reachable form where you look for it |
| Settings (new) | – | Large title "Settings" and "Make Keihi feel like yours.", collapsing into a small centred title. A Light / Dark row with a sun-and-moon toggle. **Personalization**: Appearance (e.g. "Indigo · Default text · Rounded"), Budget and currency, Categories. **Data and privacy**: Learned stores, Tax relief, Privacy, Show intro again. **AI and scanning**: Scan feedback (debug builds also show the counts per model, and an AI model row). **Account**: Change password, Log out (as before, no question), Delete account (same confirmation). No Alerts section (Keihi has no reminders), no Export, Language or Security rows (there is no export, translation or app lock) | Grouped by what people come to change; each row shows its current value |
| Appearance (new) | Three mode cards and colour swatches on Profile | Large title and "Every change previews instantly.", a live preview (month total and a receipt row), dark mode toggle and Match phone, **Theme color** (the swatch has a check ring; its name in the accent colour), **Text size** (Small, Default, Large, Extra large), **UI style** (Rounded, Soft, Crisp). Changes preview app-wide at once; a bar shows "N changes", Discard and Review; Review lists each change ("Theme color: Indigo to Pink") and Apply saves it. Leaving with unsaved changes asks "Discard changes?" | You see the result before you keep it, and nothing is saved by accident |
| Privacy | A sheet | A screen with a large title and the same five points, word for word, in three groups (Reading a receipt, What is kept, Your choice). The sheet before the first scan is unchanged | Easier to read; the same promise |

### Text size and UI style
- **Text size** (`textScale`: `small` 0.9, `normal` 1.0, `large` 1.15, `extraLarge` 1.3) multiplies the phone's own
  font size (`KeihiTextScaler`), so a phone set to large text stays large. Missing means Default.
- **UI style** (`uiStyle`) sets the shared tokens, so no widget has its own rule:

| Style | `Radii.s / m / l` | Cards | Buttons | `Shadows` |
|---|---|---|---|---|
| Rounded (default) | 12 / 20 / 28 | Tone and a hairline border | Pills | As above |
| Soft | 16 / 26 / 34 | No border, lifted by a soft shadow (elevation 2) | Pills | Larger, softer blur |
| Crisp | 6 / 10 / 16 | A firmer hairline border | Corners of `Radii.s` | Small and close |

  `Radii` reads `Radii.style`, which the app sets from the saved (or previewed) settings before it builds the theme.
- The Appearance screen keeps a draft (`AppearanceEditor`) and publishes it through `appearancePreview`; the app shows
  the preview instead of the saved settings until it is discarded, applied, or the screen closes.

### Motion
| What | Duration | With "reduce animations" on |
|---|---|---|
| Sun / moon toggle | A spring (`Springs.snappy`: stiffness 500, damping 26) with a small overshoot; the sun turns into the moon halfway | Jumps |
| Settings rows | Staggered entrance (first 8) and press-scale, as elsewhere | Rows show at once; no scale |
| Small title in the app bar | Fades in once the large title has mostly scrolled away (150 ms) | Instant |
| Appearance changes bar | Slides and fades in and out (250 ms) | Instant |
| Profile budget arc | Fills over 600 ms, like the Ledger ring | Final value at once |

### Data
The only data additions are two optional profile fields, `textScale` and `uiStyle`. A profile without them looks
exactly as before (Default text, Rounded). `themeMode` and `themeColor` are read and saved as before. Everything on
Profile and Settings comes from the signed-in user's own profile, transactions and learned stores; logging out
resets the look to the defaults on the login screen.

## Visual upgrade, phase 1: colour and systems (branch design/visual-upgrade)

### The three-colour rule
"Two colours that get along, one that gets clicked." Every screen is built from three roles in
`lib/theme/keihi_theme.dart`:

| Role | Light | Dark | Use |
|---|---|---|---|
| SURFACE (`KeihiColors.surface`, `surfaceDark`) | off-white #FDFDFB | #1C1B1A | page backgrounds |
| INK (`KeihiColors.ink`, `cream`) | charcoal #3F3D3B | cream #EDEAE4 | text and icons, text on accent fills |
| ACCENT (`KeihiColors.accent`, or the chosen themeColor) | yellow #FDC93A | the same | the one solid fill per screen |

- **Before:** quick-action tiles, settings and Privacy icon tiles, the profile avatar and the Ask Keihi question
  bubble were solid yellow (`primaryContainer`), so the main action had to compete with eight other yellow blocks;
  stat icons, "See all" and other links were accent-coloured text; the Material seed added its own hues (a green
  tertiary for yellow, lavender containers for Indigo and Purple).
  **After:** a solid accent fill only on a screen's main action (Scan, Save, Review, Sign in, Get started, Apply).
  Tiles, chips, stat icons and tonal buttons use the accent *tint* (16% over the surface, 22% in dark mode;
  `BrandColors.tint`, also the scheme's `secondaryContainer`) with INK icons; selected chips add a 1.5 dp ring.
  Links are INK at weight 700. The tertiary roles are the amber status colour.
  **Why:** the eye goes to the one solid accent, so the main action is found at once; yellow text on off-white is
  1.5:1 and unreadable, INK on the tint is above 10:1.
- Green (`good`), amber (`warn`) and red (`error`) are for status only: the budget ring and bars, the trend chip,
  errors and success. Category colours appear only inside category icons, chips and charts.
- The accent setting changes only the accent; SURFACE and INK are the same for every accent.
- Contrast (tested in `test/palette_test.dart`): INK on ACCENT 7.0:1, INK on SURFACE 10.6:1, cream on the dark
  surface 14.3:1; every accent's tint, fill and accent text reach 4.5:1 in both modes.
- The theme and `BrandColors` have value equality, so rebuilding the theme no longer animates a theme change.

### Category colours (`lib/theme/category_style.dart`)
- **Before:** bright colours in the widget file, one value for both modes; Food was orange (close to the accent)
  and Shopping violet. **After:** one map with a muted light and dark colour and an icon per category, and ten muted
  fallbacks chosen by a stable hash of the name for custom categories. Every colour is 3:1 or more on the page and
  cards in its mode, below 0.7 saturation and outside the yellow hue band. **Why:** categories should be told apart
  without looking like the thing to tap; the icon and label always go with the colour.

### Budget ring
- **Before:** the ring was the header colour until over budget, then red. **After:** brand colour below 60% used,
  amber from 60% to 85%, red above 85%, fading between states, with a status line under it ("On track", "Getting
  close", "Almost at limit", "Over budget") that screen readers hear with the percentage. The same thresholds colour
  the category budget bars, the budget alert bar and the Profile ring. The budget maths is unchanged.
  **Why:** a warning before the limit, in words as well as colour.

### Trend on the total and the sparkline
- **After:** under the month total, a chip with the change against the same number of days of last month ("down
  12% vs last month"), hidden when last month has nothing to compare. A drop is green, a rise INK (not alarming).
  The Daily average card has a 14-day sparkline. **Why:** "is this a lot?" is answered next to the number.

### Day grouping
- **Before:** one long list. **After:** the Transactions list sits under "Today", "Yesterday" and date headers, each
  with that day's total (a heading for screen readers). Filters, swipe to delete with Undo and the totals are
  unchanged; the Ledger's Recent transactions stays a short list. **Why:** receipts are remembered by day.

### Header contrast
- **Before:** secondary header text ("9 receipts", "Budget RM 500.00") was INK at 80%: 4.1:1 on the deep end of the
  yellow gradient. **After:** `BrandColors.onHeroMuted` is raised until it reaches 4.5:1 on both ends of the
  gradient, and all header text goes through `readableOn`/`mutedOn` (`lib/theme/contrast.dart`), checked for every
  accent in both modes. **Why:** WCAG AA for normal text, on the whole gradient and not only its light end.

### Number styling
- **After:** `AmountText` shows an RM amount (still `formatMoney`) in tabular figures at weight 700 or heavier;
  the count-up, the amount Hero and the stat values share its style. **Why:** digits keep their width, so a count-up
  doesn't jitter and columns of amounts line up; amounts stand out from their labels.

## Visual upgrade, phase 2: screens and flows (branch design/visual-upgrade)

### Motion rules for this phase
Every animation here is short (150 to 350 ms, one spring), only decorates something that is already happening, and
is instant with "reduce animations" on. None of them is awaited: saving, scanning, signing in and navigation run at
their own speed and the motion follows.

### Receipt-paper detail (`widgets/receipt_paper.dart`)
- **Before:** opening a saved receipt showed only the edit form. **After:** the receipt first appears as paper (torn
  zigzag edges, a soft shadow along them, dashed separators, dotted leaders from each item to its price, a bold
  TOTAL, a decorative barcode from the id), following the form below as it is edited. **Why:** people recognise
  their receipt at a glance; the form stays for changes, so nothing was lost.

### Charts
- **Before:** flat bars and a small pie. **After:** rounded accent bars with a soft gradient, light dashed grid
  lines, the tap-to-show tooltip with rounded corners; a donut with the month total inside and a colour-keyed
  legend; a sentence under each chart ("Highest: 3 Dec, RM 40.00..."). **Why:** the summary makes the chart readable
  for screen readers and for anyone who doesn't read charts; no data shows just that line.

### Empty and loading states
- **Before:** spinners, and a different empty message on every screen. **After:** an own shimmer over placeholder
  shapes of the real layout, and one `EmptyState` (a mascot mood, one friendly line, at most one action) for no
  receipts, no results, no learned stores, no insights and offline. **Why:** a skeleton shows what is coming and
  feels faster than a spinner; one empty-state pattern always offers the next step.

### Scan viewfinder (`widgets/scan_viewfinder.dart`)
- **After:** over the captured photo, accent corner brackets draw in, a scanning line moves while the text is read
  and the AI runs, and a check pops in when the receipt has been read. **Why:** the wait feels like progress; the
  three step rows still say exactly what is happening.

### Sign in and sign up
- **After:** the form card slides up on a spring with its fields one after another; a green tick when the email
  looks right; while signing in the form dims and "Signing you in..." shows with the reading mascot, then "Welcome
  back, Aina" (or "Welcome to Keihi, Aina!") with the happy mascot during the existing fade into the app.
  **Why:** a clear "it's working" and a personal hello, without ever making sign-in slower.

### Greetings (`models/greetings.dart`)
- **Before:** "Hi, Aina". **After:** "Good morning / afternoon / evening, Aina" or "Still up, Aina?" by device time,
  with a subline from the user's own data, in priority order: over budget, close to budget, receipts today, a
  streak, "No receipts today yet. Tap Scan", or a neutral line; the mascot's mood matches. All strings are in one
  file. **Why:** the first line on the home screen says something useful about today, without an AI call.

### Collapsing header and swipe actions
- **After:** once the big total scrolls away, a compact bar keeps the total and a small budget ring in view (tap
  to go back to the top). Rows swipe right for Edit and left for Delete with Undo, and both are TalkBack actions.
  **Why:** the most important number never leaves the screen, and the two common row actions are one gesture away
  for everyone.

## Visual upgrade, phase 3: recap, streaks and badges (branch design/visual-upgrade)

### Keihi recap (`models/recap.dart`, `screens/recap/recap_page.dart`)
- **Before:** a month could only be read as lists and charts. **After:** a full-screen story of 7 pages (intro,
  total with the trend, top category, busiest and lightest day, top store, tax relief, closing) with segmented
  progress, tap right or left, hold to pause and a 5 s auto-advance. A home smart card offers it in the last 3 and
  first 7 days of a month; Profile > Insights lists past months. **Why:** a short, shareable look back that rewards
  keeping receipts. Every number comes from Dart; the only AI line is the already cached insight, so opening a
  recap costs no AI call. Over budget, the closing is supportive, not a telling-off.

### Streaks and badges (`models/badges.dart`, `widgets/streak_badges_card.dart`)
- **After:** a Profile card with a flame, "N-day streak" (a day without a receipt yet does not break it until it
  ends) and six badges: First scan, 7-day streak, 30 receipts, Tax relief finder, Under budget, Store teacher.
  Locked ones are greyed with a lock and say how to get them. A new badge gets one short moment with the happy
  mascot. **Why:** small goals that point at the app's real habits (scan, keep going, tag tax relief, stay in
  budget, teach stores). All of it is worked out from existing data, so nothing new is stored in Firestore; what
  has been celebrated is remembered on the phone only.

## Visual upgrade: summary and reasons

### The choices behind the whole pass
- **Three-colour rule.** Surface, ink and the accent; the accent is for the main action and the brand moments
  only, its 16% tint for selected and tonal things, and amber/green/red only for status. The screens read calmer,
  and colour always means something.
- **Contrast.** Text on the coloured header is checked to 4.5:1 for every accent in light and dark (`contrast.dart`
  picks INK or cream when a colour fails); yellow is never used as text or a thin line on white (amber `primary`
  instead).
- **Motion.** Short (150 to 350 ms) springs and fades that follow what is happening and never hold it up; one
  helper set (`widgets/motion.dart`); everything shows its final state at once with reduce animations, and the
  recap's auto-advance is off then and with a screen reader.
- **Greetings.** Plain words about the user's own day from their own numbers, never an AI call, all strings in one
  file so they can be reviewed and translated.
- **Recap.** Built on the same stats as the dashboard, so the story and the Ledger always agree.

### Before and after, per screen
| Screen | Before | After |
|---|---|---|
| Sign in / Register | A plain form | A sliding card, staggered fields, an email tick, "Signing you in" and a welcome with the mascot |
| Ledger (home) | "Hi, name", a total, a budget ring in one colour | A time-of-day greeting with a useful subline, a status-coloured ring with a label, a trend chip and sparkline, a compact bar when scrolled, swipe Edit / Delete, the recap card |
| Transactions | One long list | Day headers with the day's count and total; shimmer while loading; one empty state |
| Charts | Flat bars, a small pie | Gradient bars with a tooltip, a donut with the total inside, a sentence under each |
| Scan | Step rows over the photo | Corner brackets, a scanning line and a check over the photo; the same step rows |
| Receipt (edit) | Only the form | The receipt as paper above the form |
| Profile | Header, stats, learned stores | Plus Streak and badges and Insights > Monthly recap; skeletons while loading |
| Every screen | Accent fills on many tiles, mixed category colours | Tonal tiles, ink text buttons, one category palette with light and dark variants, bold tabular amounts |
