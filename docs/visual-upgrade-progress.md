# Visual upgrade progress

Branch `design/visual-upgrade` (from `docs/claude-md`, which holds everything up to `fix/duplicates-privacy-learned`).
If a session is interrupted, read this file first and continue with the next unticked item of the current phase.

## Checklist

Phase 1: colour and systems
- [x] 1 Three-colour system
- [x] 2 Category colour system
- [x] 3 Smarter budget ring
- [x] 4 Trend on the total
- [x] 5 Day grouping
- [x] 6 Header contrast
- [x] 7 Number styling

Phase 2: screens and flows
- [x] 8 Receipt-paper detail
- [x] 9 Chart restyle
- [x] 10 Empty and loading states
- [x] 11 Scan viewfinder
- [x] 12 Sign-in and sign-up animation
- [x] 13 Greetings
- [x] 14 Collapsing home header and swipe actions

Phase 3
- [x] 15 Keihi recap
- [x] 16 Streaks and badges

## Baseline

- 2026-12-08, before item 1: `flutter analyze` no issues; `flutter test` 584 passed, 0 failed.
- After phase 1 (tag `visual-phase1`): `flutter analyze` no issues; `flutter test` 648 passed, 0 failed (64 new
  tests, no new failures; one existing test was updated: the category contrast check in
  `chart_and_skeleton_test.dart` now checks the dark variant on dark backgrounds).
- The untracked `docs/prompts/` was committed on `docs/claude-md` as "wip: before visual upgrade".

- Phase 2 start (2026-12-08): analyze no issues, 648 passed, 0 failed (same as the end of phase 1).
- After phase 2 (tag `visual-phase2`): analyze no issues, 698 passed, 0 failed (50 new tests, no existing test changed).
- Phase 3 start: analyze no issues, 698 passed, 0 failed.
- After phase 3 (tag `visual-phase3`): analyze no issues, 727 passed, 0 failed (29 new tests: 11 recap, 18 streaks
  and badges; no existing test changed). Whole pass: 584 to 727, no new failures.

## Decisions

- Item 1: the dark surface stays #1C1B1A (the existing ink-based dark surface, a shade below INK #3F3D3B, which
  is used for the highest container). Cream text is the existing #EDEAE4 (14.3:1).
- Item 1: the tint is the accent at 16% over the surface (22% in dark mode, where 16% was too faint). It is the
  scheme's `secondaryContainer` for every accent, so selected chips, the nav indicator and `FilledButton.tonal`
  follow it without per-screen changes. `BrandColors.tint`/`onTint` name it for tiles.
- Item 1: the scheme's tertiary roles (a seed hue: green for yellow, blue-violet for teal, and so on) are mapped to
  the amber status colour. Every existing tertiary use was a warning (Check tag, near-limit bars, the review
  banner, the Checks card, the currency note, possible duplicates), so they now read as status.
- Item 1: icon tiles that used a solid accent (`primaryContainer`: quick actions, settings rows, Privacy, App lock,
  the theme row, scan option avatars, the profile avatar placeholder, the Ask Keihi question bubble) are tonal
  now. Solid accent fills stay on the main actions (FilledButton, the Scan button, the FAB).
- Item 1: TextButtons ("See all", "Cancel"...) are INK with weight 700 app-wide instead of accent text.
- Item 1: selected chips get a 1.5 dp ring in `primary` (amber for yellow, as yellow on off-white is too faint for a
  state indicator).
- Item 1: the chip border and `BrandColors` now have value equality. Before, every rebuild of `keihiTheme` for a
  non-yellow accent made a "different" theme, so MaterialApp animated a theme change each time; now it doesn't.

- Item 2: colours and icons live in `lib/theme/category_style.dart`; `lib/widgets/category_style.dart` keeps the
  widgets (`CategoryIcon`, `CategoryAvatar`) and payment/relief icons and re-exports the theme file, so existing
  imports still work. New palette: muted terracotta, slate blue, plum, rose and warm grey (the old orange Food
  sat too close to the amber/yellow accent, and the old violet Shopping was one of the stray purples).
- Item 2: Ask Keihi answers are plain text with no category drawing, so there was nothing to colour there.
- Item 2: category budget bars keep a status colour for the bar (item 3); the category is shown by its icon.
- Item 3: four states, not three: between 85% and 100% the ring is red but the budget is not over yet, so it says
  "Almost at limit"; "Over budget" is only shown when more is spent than the budget. Below 60% the ring keeps the
  header's brand colour (the total's colour). The status line sits under the ring, and the ring's Semantics label
  is "Budget used: N%. <status>". The same thresholds colour the category budget bars (Budgets page), the
  budget alert card's bar and the Profile ring (which used 80% before). `lib/models/budget_status.dart`.
- Item 4: "same number of days" = days so far in the current month (today's date), or the whole month for a past
  month; a shorter previous month just ends earlier. The chip is hidden when last month has no receipts, or none in
  those days (no 0 to divide by). It is a solid surface pill under the total, next to "N receipts", so its text
  keeps its contrast on every header colour; a drop is in the good (green) status colour, a rise in INK. The
  sparkline is the 14 days ending today (or the month's last day for a past month), across month boundaries, in
  `onSurfaceVariant` with an INK dot on the last day; it is hidden when those days are all zero, and is excluded from
  semantics (the card's number is read). `lib/models/month_trend.dart`, `lib/widgets/trend_chip.dart`.
- Item 5: dates after "Yesterday" read "Sat, 5 Dec 2026" (weekday + the existing `formatDay`). Day headers are
  only on the Transactions page (every month, All time and every filter); the Ledger's Recent transactions stays a
  short plain list. Headers are Semantics headings ("Today, 2 receipts, RM 13.30"); rows, swipe to delete, Undo,
  filters and the total card are unchanged. `lib/models/day_groups.dart`.
- Item 6: the secondary header text was INK at 80% opacity: 5.1:1 on the light end of the yellow gradient but only
  4.1:1 on the deep end. `BrandColors.onHeroMuted` now starts at 80% and is raised in 5% steps until it reaches
  4.5:1 on both ends (`mutedOn` in `lib/theme/contrast.dart`); `onHero` and the total go through `readableOn`, which
  keeps the colour when it passes and otherwise picks INK or cream. Checked for all 7 accents in light and dark.
- Item 7: `AmountText` (lib/widgets/amount_text.dart) is used for every amount shown on its own (list rows, day
  headers, totals, the donut legend, relief rows, review item prices, the Appearance preview); the count-up, the
  amount Hero flight and stat values use `AmountText.styleOf`. Amounts inside sentences ("RM 20.00 left", "of RM
  500.00") keep the existing `money()` style (tabular, the sentence's weight), since bolding part of a sentence
  would read oddly. `formatMoney` is unchanged. Crossed-out original prices stay w500.
- Item 8: Keihi has no read-only detail screen: tapping a receipt opens `ReviewPage.edit`. So the paper receipt
  (`lib/widgets/receipt_paper.dart`) sits at the top of that screen and follows the form as it is edited (a live
  preview built from the fields on screen); the whole edit form, delete, the photo/PDF link, warranty, currency,
  Needs review and the AmountHero flight are unchanged below an "Edit details" heading. New scans and Add expense
  are unchanged (they have no saved receipt yet). Delete from this screen still asks to confirm (as before);
  Undo is on the list's swipe, as before. Item prices on another currency's receipt are in that currency (as
  saved), the TOTAL line is RM. Paper: white on the off-white page, `surfaceContainerHigh` in dark mode.
  `PhysicalShape` with the zigzag clipper gives the shadow along the torn edges.
- Item 9: the bars use the accent as a soft gradient (60% to 20% towards the surface), the highlighted or tapped day
  a solid `primary` gradient (amber with yellow, so it is visible on white). The tap-to-show tooltip was already
  there; it now has rounded corners, a margin and stays inside the chart. The donut has the month total inside,
  starts at 12 o'clock and has a colour key per legend row; at large text the legend moves under the donut. Both
  cards end with a plain-language summary; with no data they show only that line. Data and maths unchanged.
- Item 10: `Shimmer` (own ShaderMask sweep, 1.2 s) replaces the Ledger skeleton's pulse; `ListSkeleton`,
  `LinesSkeleton` and `TilesSkeleton` replace the spinners on All transactions, learned stores, budgets, Tax
  relief, Year summary and Appearance, and show while the Profile stats and learned chips, the month's insights
  and an Ask Keihi answer load. `EmptyState` (`lib/widgets/empty_state.dart`) covers no receipts (Scan a receipt),
  no results (Clear filters / Clear search), no learned stores, no insights (when the insight fails to load) and
  offline (a stream error on the Ledger or Transactions, with Try again, which subscribes again). The learned
  stores empty state has no button: that page can't switch to the Scan tab, and "Scan and save a receipt" is in
  the line. Switches use the existing FadeSwitcher (an AnimatedSwitcher, instant with reduce animations).
  The Ask Keihi sending state keeps its mascot and line, with a shimmering answer under it.
- Item 11: Keihi captures with the system document scanner, camera or gallery, so the effect is on the
  processing screen over the captured photo (`lib/widgets/scan_viewfinder.dart`): accent corner brackets with a
  dark edge (visible on light paper and dark tables) that draw in, a scanning line with a soft glow while the text
  is read and the AI runs (steps 1 and 2), and a check that pops in at step 3 ("Checking the numbers"), just
  before the review opens. The review page is pushed as before; nothing waits for the animation. A PDF has no
  photo, so it keeps its file tile. Capture, picking and the pipeline are unchanged.
- Item 12: improved the existing login screen; the Firebase Auth calls, error texts, forgot password, the shake,
  the mascot reactions and MorphButton are unchanged. The form is now a raised card that slides up 24 dp on a
  spring (`Springs.gentle`, new preset beside `snappy`) with its fields staggered (the existing StaggerScope). The
  email field gets a green tick when the format looks right (display only). Focus borders already animate in
  Material's InputDecorator, so nothing was added for them. While signing in the form dims and a full-screen
  `AuthMoment` (`lib/screens/auth/sign_in_flow.dart`) shows the reading mascot and "Signing you in..." /
  "Creating your account..."; on success it changes to "Welcome back, <first name>" / "Welcome to Keihi, <first
  name>!" with the happy mascot (there is no "wave" expression; happy is used). Navigation is not touched: the app
  still switches on `authStateChanges` and fades in over the existing 500 ms (`_LoginSwitch` in main.dart), and the
  welcome is seen during that fade, so it lasts under 700 ms and never delays anything. With reduce animations the
  switch is instant (text only, as before). The sign-in first name comes from the Firebase account's display name
  (set at registration) so nothing is read from Firestore first; older accounts without one see "Welcome back".
  On register the name typed in the form is used, then the existing first-run intro follows. On an error (wrong
  password, no network) the overlay goes and the form comes back with the shake and the error, as before.
  The labels stay "Log in" and "Register" (existing tests and wording).
- Item 13: every greeting string is at the top of `lib/models/greetings.dart`. "Close to budget" is 80% or more
  of the monthly budget (the brief's number, separate from the ring's 60/85% colours). A streak is consecutive days
  with a receipt ending today, or ending yesterday when nothing is saved yet today, shown from 2 days. "No
  receipts today yet. Tap Scan" shows in the day (new users too); at night (22:00 to 04:59) the neutral line is
  "Rest well. Your receipts will wait", so the app doesn't nudge to scan at midnight. The mascot: worried when over
  budget, sleepy at night, happy with receipts today or a streak, otherwise idle (calm); the existing "sleepy"
  expression was reused. The entrance plays once per app run (a static flag), and the part of the day is checked
  again when the app resumes. `HomeGreeting` replaces the Ledger's "Hi, name" row; the photo and the coin-landing
  happy moment are kept.
- Item 14: the Ledger stays one ListView (greeting, avatar, month picker and the big total scroll as before); a
  `CompactTotalBar` (`lib/widgets/compact_total_bar.dart`) slides down at the top once the header has scrolled
  away, with the same MonthStats total, a 28 dp ring in the budget status colour, and "Back to the top" on tap
  (instant with reduce animations). It hides again as soon as the header comes back. A ValueNotifier drives it,
  so scrolling doesn't rebuild the page. Rows: swipe right reveals Edit (tonal) and opens the existing edit
  screen, the row snapping back (`confirmDismiss` returns false; a shorter 220 ms movement); swipe left reveals
  Delete (red) with the existing delete and Undo, unchanged. Both are TalkBack custom actions on the row. The
  Android back gesture is untouched (no PopScope or edge handlers).
- Item 15: the brief says "6 pages" but lists 7 (intro, total, top category, busiest and lightest day, top store,
  tax relief, closing), so the recap has those 7. Numbers come from `RecapData` (`lib/models/recap.dart`), built on
  `MonthStats`, `MonthInsightStats` (top category) and `MonthTrend`; stores are grouped by their display name. The
  only AI text is the first sentence of the cached insight (`Repo.readInsight`), shown on the last page only when
  its stats key still matches; no AI call is made. A month needs 3 receipts (the insight card's rule) for the home
  card and the Profile list; an empty month never opens. Home card window: the last 3 days of a month (that month)
  and the first 7 days (the month before), at the priority budget alert, recap, recurring bill, insight. "Later"
  hides it for that month on this phone only (DeviceStore key `recapClosed:<uid>:<yyyy-MM>`), not in Firestore.
  Profile has a new "Insights" group with a "Monthly recap" row that lists past months (up to 12). Auto-advance is
  off with reduce animations or a screen reader (they move with a tap or the Next button); pages then change
  without motion. Over budget, the closing page is supportive ("Next month is a fresh start", winking mascot), not
  worried. The Done button uses the page's text colour as its fill, because the brand yellow would vanish on the
  yellow gradient. The smart card order is in `SmartCardSlot` (Firebase-backed), so it is not unit tested.
- Item 16: streaks and badges are worked out from the data on every build (`lib/models/badges.dart`); no Firestore
  field. The streak is `receiptStreak` from item 13 (ending today, or yesterday while today has no receipt yet);
  the card also shows the best run ever (`longestStreak`). Badge rules: First scan = any receipt that is not typed
  in (source not manual/recurring); 7-day streak = any run of 7 days, even an old one, so a badge never relocks;
  30 receipts = 30 saved; Tax relief finder = any item with a relief tag; Under budget = a finished month (before
  this one) with receipts and a total at or under the monthly budget. Keihi keeps only the current budget, so past
  months are checked against it, and no budget (0) means locked. Store teacher = 5 learned stores, counted after
  grouping (duplicates count once). The card is on Profile between "What Keihi has learned" and "Insights": a
  flame (filled and tinted while a streak runs), "N-day streak" with the best run or a hint, "N of 6 badges" and 6
  medals (tinted with a primary ring when unlocked, greyed with a lock when not; tap one for its hint; 48 dp; each
  read as "title, unlocked" or "title, locked. hint"). The "just unlocked" moment is a dialog with the happy
  mascot and the new badges popping in (elastic scale, none with reduce animations); several new badges share one
  dialog. Ids already celebrated are saved on this phone only (DeviceStore `badgesSeen:<uid>`) before the dialog
  shows, so it is once per badge even if the app closes. It waits until the receipts and stores have loaded and
  only runs while Profile is the visible tab: Profile in the HomeShell IndexedStack now sits in a `TickerMode`
  that is on only for that tab (it also stops hidden Profile animations). On a new phone or after reinstalling,
  existing badges are celebrated once more (the brief keeps this off Firestore).

## Hard-coded colours not replaced

(`Color(0x...)` outside `lib/theme/`, in files this pass did not touch)
- `lib/widgets/coin_pop.dart:195, 199, 204`: the coin's rim, shine and "RM" mark (drawing only).
- `lib/screens/profile/appearance_page.dart:359`: the selected style card's shadow.

## Noticed but not changed
- The empty Ledger's "Scan a receipt" button is tonal (FilledButton.tonal). It is that state's main action, but
  the Scan button in the navigation is already the solid accent on the same screen, so it was left tonal.
- Category budget bars and relief progress bars on the Tax relief / Year summary pages use `primary` and
  `tertiary` (now amber) for "full"; they are relief caps, not budgets, so the ring thresholds were not applied.
- `lib/theme/keihi_theme.dart` still has the shadow colours as literals inside `Shadows` (tokens by design).
- Deleting from the edit screen still uses the confirm dialog with no Undo (as before); Undo is offered on the list's
  swipe and the new TalkBack Delete action.
- Badges celebrated are remembered per phone, so a reinstall or a second phone shows them once more (kept off
  Firestore on purpose).
- "Under budget" checks past months against today's monthly budget, as Keihi keeps no budget history.
- The welcome on sign-in uses the Firebase display name; accounts created before registration saved one show
  "Welcome back" without a name.
