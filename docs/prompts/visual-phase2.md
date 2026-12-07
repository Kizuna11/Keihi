You are working on my Flutter app "Keihi" (Android, Material 3, Firebase Auth, Firestore, Google ML
Kit OCR, Gemini through Firebase AI Logic). It is my final year project. Work from the current local
code. Do NOT pull or fetch from GitHub. Read CLAUDE.md (if it exists), docs/design.md,
docs/features.md and docs/visual-upgrade-progress.md first, and search the code to find things.

THIS RUN: PHASE 2 OF 3 (items 8 to 14 of 16). Do ONLY these items, then stop after the short report at
the end. Do not start Phase 3.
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
  "wip: before visual phase 2". Never discard anything.
- Make sure you are on the branch design/visual-upgrade (git checkout design/visual-upgrade if not).
  Check that the tag visual-phase1 exists and that items 1 to 7 are ticked in the progress file. If
  Phase 1 is not finished, finish its unticked items first using the Phase 1 item descriptions in
  docs/prompts/visual-phase1.md, then continue.
- Run flutter pub get, flutter analyze and flutter test and compare with the baseline in the
  progress file. Add no new failures.
- If this session is interrupted, compacted or restarted, FIRST read the progress file and continue
  with the next unticked item of THIS phase. Do not redo finished items.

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

======================== PHASE 2: SCREENS AND FLOWS ========================

8. RECEIPT-PAPER DETAIL SCREEN
   - Redesign the receipt detail view as a paper receipt: a ReceiptPaper widget with a zigzag torn
     top and bottom edge (CustomClipper), a soft shadow, dashed separators, dotted leader lines
     between each item and its price, a bold total line, and a small decorative barcode drawn from
     the receipt id. Use the theme's surface colours (a slightly lighter paper on dark mode).
   - Keep EVERYTHING that exists now: edit, delete and undo, category, payment method, tax relief
     tags, warranty, foreign-currency lines, the merchant edit path and the local photo or PDF
     link. Only the look changes. Handle 1 item, 20 items and very long merchant names.

9. CHART RESTYLE
   - Restyle the existing charts without changing their data: rounded bars in the ACCENT with a soft
     gradient, a tooltip that appears only after tapping a bar and is anchored to it, light grid
     lines, and a donut using the category colours with a legend list (category, amount,
     percentage). Provide a text summary under each chart for accessibility. Handle no data and a
     lot of data.

10. EMPTY AND LOADING STATES
   - A Skeleton shimmer widget (own implementation, no package) used instead of spinners on the
     ledger, All transactions, Profile stats, learned stores, budgets, insights and Ask Keihi.
   - An EmptyState widget (mascot expression, one friendly line, one action button) for: no
     receipts, no search results, no learned stores, no insights yet, offline. Use AnimatedSwitcher
     between loading, empty and loaded.

11. SCAN VIEWFINDER
   - On the scan flow, add animated corner brackets and, while OCR and AI are running, a gentle
     scanning line over the captured image with the three existing steps, then a success check.
     Do NOT change how the photo is captured or picked, or the scan pipeline. If the app uses the
     system camera or a document scanner, apply the effect to the processing screen shown over the
     captured image instead of the live camera.

12. SIGN-IN AND SIGN-UP ANIMATION (improve the existing login; Firebase Auth logic stays as it is)
   - Opening: the mascot sits in the curved header and the form card slides up with a spring
     (motion presets if they exist), with the fields entering one after another.
   - Fields: the email field shows a small green check once the format is valid; the password field
     has a show/hide eye; focus borders animate; keep all existing validation texts. On a wrong
     password or error: the existing shake, red state and error text.
   - On "Sign in": the button shrinks into a spinner, the form dims, and a full-screen "Signing you
     in..." moment appears with the mascot in "reading" mode (or the coin spinning). On success the
     text changes to "Welcome back, <first name>" with the mascot happy, then the app moves to the
     ledger home where the total counts up. After a successful sign-in this moment must last at
     most about 700 ms and must never delay navigation once the user data is ready. On failure,
     return to the form with the shake and the error.
   - On "Create account" success: "Welcome to Keihi, <first name>!" with a mascot wave, then the
     existing first-run intro.
   - Do not add Apple or Google sign-in or any new auth method. Reduce animations: instant changes,
     text only. Keep forgot-password and every existing behaviour.

13. GREETINGS
   - Home greeting by local device time: "Good morning" (05:00 to 11:59), "Good afternoon" (12:00 to
     17:59), "Good evening" (18:00 to 21:59), and at night (22:00 to 04:59) "Still up, <name>?".
     Use the first name from the profile, falling back to "there". Put all greeting strings in ONE
     file so I can edit them later.
   - A short subline under the greeting, computed from existing data with NO AI call, with this
     priority: over budget, close to budget (80% or more), "N receipts today", an active streak
     ("5 day streak"), "No receipts today yet. Tap Scan", otherwise a friendly neutral line.
   - The mascot expression matches (happy, calm, worried when over budget, sleepy at night; add a
     "sleepy" expression to the Mascot if it is easy). The greeting animates in once per app
     open (a short fade and slide), not on every rebuild, and it refreshes when the part of the day
     changes while the app is open (check on resume).
   - Semantics reads the full greeting and subline. Tests: boundaries at 04:59, 05:00, 11:59, 12:00,
     17:59, 18:00, 21:59 and 22:00, the name fallback, and the subline priority.

14. COLLAPSING HOME HEADER AND SWIPE ACTIONS
   - As the ledger home scrolls, the big total and ring collapse into a compact bar that shows the
     total (and a small ring) and stays visible; scrolling back expands it. The totals and budget
     maths do not change. Keep the greeting, avatar and month picker working.
   - Receipt rows: swipe right reveals Edit (tonal) and swipe left reveals Delete (red) with a spring
     snap, using the EXISTING edit and delete-with-undo actions. Also expose them as Semantics custom
     actions so they work with TalkBack. Keep Android's back gesture working.

AFTER ITEM 14
- Tests where easy: the greeting boundaries at 04:59, 05:00, 11:59, 12:00, 17:59, 18:00, 21:59 and
  22:00, the name fallback, the subline priority, the sign-in state machine (idle, loading, success,
  error) if it is separable, and that Skeleton, EmptyState and ReceiptPaper build.
- Add a one-line comment at the top of each new file. Extend the "Visual upgrade" section in
  docs/design.md with a before and after note for items 8 to 14 and the reason for each choice
  (motion, greetings, empty states).
- Run flutter analyze and flutter test once more and compare with the baseline.
- Create the git tag visual-phase2. Do NOT push or merge anything.

SHORT REPORT FOR PHASE 2 (keep it brief)
- Items done, anything skipped and why, decisions made, and test results compared with the baseline.
- Phone test steps for this phase: receipts with 1 and 20 items and long merchant names, a receipt
  with warranty or a foreign currency, delete and undo, charts with no data and lots of data,
  loading on a slow connection, a scan, the sign-in animation (wrong password, right password, a new
  account, airplane mode so it does not get stuck), greetings at different times (change the phone
  clock), the collapsing header, swipe actions, light and dark mode, the largest text size, "reduce
  animations" on, and the regression check (scan a normal receipt, edit and save, delete and undo,
  open an old receipt, check the dashboard total, log out and in, second account isolation).
- Then tell me: "Phase 2 done. Next: type /clear, then run docs/prompts/visual-phase3.md".
