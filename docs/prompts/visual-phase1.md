You are working on my Flutter app "Keihi" (Android, Material 3, Firebase Auth, Firestore, Google ML
Kit OCR, Gemini through Firebase AI Logic). It is my final year project. Work from the current local
code. Do NOT pull or fetch from GitHub. Read CLAUDE.md (if it exists), docs/design.md and
docs/features.md first, and search the code to find things.

THIS RUN: PHASE 1 OF 3 (items 1 to 7 of 16). Do ONLY these items, then stop after the short report at
the end. Do not start Phase 2.
Do the items below in order, in one run. Do NOT stop between items, do NOT ask me to say "continue",
and do NOT ask me questions: when something is unclear, choose the most reasonable option and note
the decision in docs/visual-upgrade-progress.md. The only reasons to stop early are: the app cannot
be made to compile, or a step would change my data or Firestore rules (skip that step, write it in
the progress file and carry on with the next item).

CONTEXT: The refactor, features, Delight pass (splash, login reactions, first-run intro, ledger home),
UI polish, Profile and Settings makeover, duplicate cleanup and the Learned stores manager are
already done. Reuse the existing theme tokens, Mascot (with expressions), PressableScale,
motion/spring helpers (if they exist), the shared bottom-inset helper, the merchant display helper,
the insights stats helper and the reduce-animations check. Do not rebuild them. Where an item below
overlaps something that already exists (for example the login animation), improve the existing code
instead of adding a second version.

STEP 0
- Run git status and git branch. If there are uncommitted changes, commit them on the current branch
  with the message "wip: before visual upgrade". Never discard anything.
- Create a branch: git checkout -b design/visual-upgrade
- Run flutter pub get, flutter analyze and flutter test. Record the baseline in the progress file. If
  some tests already fail, list them, do not fix unrelated ones, and make sure you add no new
  failures.
- Create docs/visual-upgrade-progress.md with a checklist of ALL 16 items (unchecked; the items are
  named: 1 Three-colour system, 2 Category colour system, 3 Smarter budget ring, 4 Trend on the
  total, 5 Day grouping, 6 Header contrast, 7 Number styling, 8 Receipt-paper detail, 9 Chart
  restyle, 10 Empty and loading states, 11 Scan viewfinder, 12 Sign-in and sign-up animation,
  13 Greetings, 14 Collapsing home header and swipe actions, 15 Keihi recap, 16 Streaks and badges),
  a "Baseline" section, a "Decisions" section and a "Noticed but not changed" section. If this
  session is interrupted, compacted or restarted, FIRST read this file and continue with the next
  unticked item of THIS phase. Do not redo finished items.

GOAL
Visual and UX upgrades only. NO change to scanning, OCR, Gemini parsing, validation, saving, totals,
Firebase Auth logic, Firestore data or rules. No new packages and no custom shaders. Everything must
work in light and dark mode, with every accent colour, at the largest text size, and with "reduce
animations" on (animations become instant). Keep touch targets at 48 dp or more, add Semantics
labels, and mark purely decorative drawings as excluded from semantics. Keep all motion short and
never let an animation delay saving, scanning, signing in or navigation. Do not copy any other
brand's logo, name, colours, photos or text: I only want general patterns.

AFTER EVERY ITEM: flutter analyze and flutter test must pass with no new failures before the commit.
If they fail, fix it before moving on. One commit per item (small commits are fine). Never leave the
app non-compiling. Tick the item in docs/visual-upgrade-progress.md right after its commit.

======================== PHASE 1: COLOUR AND SYSTEMS ========================

1. THREE-COLOUR SYSTEM ("two colours that get along, one that gets clicked")
   - Define the palette in the theme tokens in three roles: SURFACE (cream, off-white #FDFDFB),
     INK (charcoal #3F3D3B) and ACCENT (Keihi yellow #FDC93A, the existing gradient stays for the
     hero header only). Dark mode: INK-based surface, cream text, same accent. The existing accent
     colour setting (themeColor) changes ONLY the accent; surface and ink stay fixed.
   - Rules to apply across every screen:
     a) Page backgrounds use SURFACE and text and icons use INK.
     b) A solid ACCENT fill is used only for the main action of a screen (Scan button, Save, Review,
        Sign in, Get started, Apply). Quick-action tiles, stat card icons, chips and secondary
        buttons become tonal: a soft surface tint with INK icons, with ACCENT only as a light tint
        (about 12 to 18% opacity) or a selected-state ring.
     c) Never put ACCENT-coloured text on SURFACE (poor contrast). Use INK text on ACCENT fills.
        Links such as "See all" use INK with an underline or weight, not yellow text.
     d) Green, amber and red are only for status (budget ring, trends, errors, success). Category
        colours appear only inside category icon tiles, chips and charts.
     e) Remove stray indigo, lavender and purple colours (for example Privacy screen icon tiles,
        selected states, sparkle icons) and map them to the three roles.
   - Search the code for hard-coded Color(0x...) values outside the theme files. Replace them with
     theme tokens in every file this pass touches, and list the rest in the progress file.
   - Add a contrast test: INK on ACCENT, INK on SURFACE, and cream text on the dark surface must all
     reach at least 4.5:1.

2. CATEGORY COLOUR SYSTEM
   - Create lib/theme/category_style.dart: one place that maps every category to a colour and an
     icon, with light and dark variants, plus a deterministic fallback colour for unknown or custom
     categories. Category colours must stay muted and distinct from the ACCENT.
   - Use it everywhere a category appears: receipt row icon tiles, chips and filters, the donut
     chart and its legend, budget bars, Ask Keihi answers, the Profile "Top categories" chips and the
     learned store chips. Never rely on colour alone: always keep the icon and the label.

3. SMARTER BUDGET RING
   - Ring colour by percentage used: brand colour below 60%, amber from 60% to 85%, red above 85%,
     animated between states. Keep the % number, and add a short status line under it ("On track",
     "Getting close", "Over budget") with matching Semantics. Do not change the budget maths.
   - Apply the same colour logic to category budget bars if they exist.

4. TREND ON THE TOTAL
   - Next to the big monthly total, a small chip with an arrow and the change compared with the SAME
     number of days in the previous month ("down 12% vs last month"). Hide it when there is no data
     for the previous month. Spending going down is shown positively, up neutrally (not alarming).
   - Add a mini sparkline (CustomPaint, last 14 days of daily totals) inside the Daily average card.

5. DAY GROUPING
   - In All transactions and filtered lists, group receipts under day headers ("Today", "Yesterday",
     then a date), each with that day's total. Keep the existing filters, search, swipe actions and
     list totals unchanged. Keep Recent transactions on the home screen as a simple short list.

6. HEADER CONTRAST
   - The secondary text on the yellow gradient header ("9 receipts", "Budget RM 500.00", etc.) is
     too light. Use INK-based text so every text on the gradient reaches at least 4.5:1 against both
     the lightest and darkest gradient colours, in every accent colour. Add a small contrast helper
     and a test for it.

7. NUMBER STYLING
   - An AmountText widget that uses tabular figures (FontFeature.tabularFigures) so digits do not
     jump during the count-up, with a heavier weight for amounts than labels. Use it for all RM
     amounts in the app. Keep the existing RM formatting helper.

AFTER ITEM 7
- Tests where easy: the palette contrast checks, category style (every category has a colour in both
  modes, fallback is stable), ring thresholds, trend calculation (previous month empty is hidden,
  same-days comparison), day grouping and day totals, the header contrast helper, and AmountText.
- Add a one-line comment at the top of each new file. Start a "Visual upgrade" section in
  docs/design.md with a before and after note for the items done and the reason for each choice (the
  three-colour rule, contrast).
- Run flutter analyze and flutter test once more and compare with the baseline.
- Create the git tag visual-phase1. Do NOT push or merge anything.

SHORT REPORT FOR PHASE 1 (keep it brief)
- Items done, anything skipped and why, decisions made, and test results compared with the baseline.
- The list of hard-coded colours you did not replace.
- Phone test steps for this phase: home and All transactions, a budget near 60%, 85% and over, light
  and dark mode, every accent colour, the largest text size, and a regression check (scan a normal
  receipt, edit and save, delete and undo, open an old receipt, check the dashboard total, log out
  and in, second account isolation).
- Then tell me: "Phase 1 done. Next: type /clear, then run docs/prompts/visual-phase2.md".
