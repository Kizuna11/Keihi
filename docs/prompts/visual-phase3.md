You are working on my Flutter app "Keihi" (Android, Material 3, Firebase Auth, Firestore, Google ML
Kit OCR, Gemini through Firebase AI Logic). It is my final year project. Work from the current local
code. Do NOT pull or fetch from GitHub. Read CLAUDE.md (if it exists), docs/design.md,
docs/features.md and docs/visual-upgrade-progress.md first, and search the code to find things.

THIS RUN: PHASE 3 OF 3 (items 15 and 16 of 16), then the final checks for the whole pass.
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
- Run git status and git branch. If there are uncommitted changes, commit them with the message
  "wip: before visual phase 3". Never discard anything.
- Make sure you are on the branch design/visual-upgrade (git checkout design/visual-upgrade if not).
  Check that the tag visual-phase2 exists and that items 1 to 14 are ticked in the progress file. If
  something is unticked, finish it first using docs/prompts/visual-phase1.md or visual-phase2.md,
  then continue.
- Run flutter pub get, flutter analyze and flutter test and compare with the baseline in the
  progress file. Add no new failures.
- If this session is interrupted, compacted or restarted, FIRST read the progress file and continue
  with the next unticked item. Do not redo finished items.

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

======================== PHASE 3: SHOWPIECES ========================

15. KEIHI RECAP (monthly story)
   - A full-screen story of 6 pages for a chosen month, with segmented progress bars at the top,
     tap right or left to move, press and hold to pause, auto-advance after about 5 seconds, and a
     close button. Pages: intro with the month and mascot; total spent with the trend and the budget
     result; top category in its category colour; the busiest and the cheapest day; the top store;
     tax relief items found (and the total); a closing page with a mascot expression that matches the
     result (happy under budget, supportive over budget) and a "Done" button.
   - All numbers come from Dart (reuse the insights stats helper). The AI sentence from the cached
     insight may be shown if it exists, but the recap must work fully without any AI call.
   - Entry points: the home smart card "Your <month> recap is ready" during the last 3 days of the
     month and the first 7 days of the next, and a "Monthly recap" row in Profile > Insights that
     lets me pick any past month that has at least 3 receipts. Keep the home rule of at most ONE
     smart card, with this priority: budget alert, recap, recurring suggestion, monthly insight.
   - Never show it for months with no data. Reduce-animations: pages change without motion.

16. STREAKS AND BADGES (calculated, not stored)
   - Streak = consecutive days with at least one receipt dated that day; today without a receipt
     does not break the streak until the day ends (yesterday keeps it alive).
   - Badges calculated from existing data only: First scan, 7-day streak, 30 receipts, Tax relief
     finder (first tax-tagged item), Under budget (a completed month under budget), Store teacher
     (5 learned stores). Locked badges are greyed with a hint. Do NOT add Firestore fields.
   - A "Streak and badges" card on Profile (flame or mascot icon, number of days, a row of badges).
     The "just unlocked" celebration (mascot happy plus a short pop) is shown once per badge, and
     remembering what was already shown is stored on the device only (shared preferences or the
     existing local storage), not in Firestore.

FINAL CHECKS FOR THE WHOLE PASS
- Tests where easy: streak and badge calculation (gaps, grace day, no data) and the recap page data.
- Add a one-line comment at the top of each new file. Finish the "Visual upgrade" section in
  docs/design.md (a before and after note per screen and the reason for each choice: the
  three-colour rule, contrast, motion, greetings, recap).
- Run flutter analyze and flutter test and compare with the baseline.
- Create the git tag visual-phase3. Do NOT push or merge anything. Leave everything committed on
  design/visual-upgrade.

FINAL REPORT (one report for all three phases)
- What was done per item (1 to 16), anything skipped and why, and the decisions you made.
- Test results compared with the baseline, and the list of hard-coded colours you did not replace.
- Phone test steps for the recap (last days of a month, a past month with at least 3 receipts, a
  month with no data), streaks and badges, plus the full regression check: scan a normal receipt,
  edit and save, delete and undo, open an old receipt, check the dashboard total, log out and in,
  second account isolation, light and dark mode, every accent colour, the largest text size, and
  "reduce animations" on.
- A screenshot and short screen-recording checklist for my report and demo (sign-in sequence,
  greeting, collapsing header, swipe actions, recap, receipt paper, ring colours, empty states,
  badges).
- Merge commands, and the "Noticed but not changed" list.
- Then tell me: "Visual upgrade done. Next: ask me to update CLAUDE.md with what changed."
