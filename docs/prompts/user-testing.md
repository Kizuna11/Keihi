Read CLAUDE.md first. Work from the local code only. Do NOT pull or fetch from GitHub. Do NOT push or merge.
Run git status, then create the branch: git checkout -b feat/user-testing. Run flutter analyze and flutter test for a baseline.
Do ALL phases below in one run without stopping to ask me. Never ask me to continue. Report once at the end.
Keep a progress file docs/user-testing-progress.md and tick each phase as you finish it, so you can resume if interrupted.

GOAL: Add an in-app feedback and user-testing feature, so I can collect evidence for Chapter 4 straight from phones.
It follows my HCI course material (Chapter 3 User-Centered Design and Testing) and my PSM1 plan (3.7.4 to 3.7.7).
It must not disturb any existing feature. It only adds screens and one Firestore collection.

SIMPLICITY RULES (highest priority; they override anything below that conflicts):
The tester must never see a calculation, a score, a formula or a number scale. All maths happens in the code and is shown ONLY on the researcher results screen.
- Every answer is a single tap on big buttons (at least 56 dp high) using face icons or plain words. No sliders, no steppers, no typing except optional comments.
- Scales are shown as five faces or five word labels (for example: Strongly disagree, Disagree, Not sure, Agree, Strongly agree). Never show the numbers 1 to 5 or 1 to 7.
  Map them to 1 to 5 internally.
- One question per screen, auto-advance after the tap, a thin progress bar and "3 of 10". A Back arrow on every screen. No scrolling pages of many questions.
- Short plain sentences (aim for 8 to 10 words), no jargon (no "SUS", "SEQ", "heuristic", "PSSUQ" anywhere in tester-facing text). Rewrite the questionnaire statements
  below into short everyday wording but keep their meaning and their positive or negative direction, so the scoring stays valid. Keep the original wording in code comments.
- No clocks or timers visible to the tester. Time is measured silently.
- Whole usability session should take under 5 minutes, the quick feedback under 20 seconds (one tap, then Send).
- Every optional thing has a visible "Skip" button. Friendly tone, a thank-you at the end, never an error-style message.
- Default for a normal tester: tiles show "Quick feedback" (open first, highlighted) and "Take the short test". "Expert review" is for evaluators and sits last with the label "For evaluators".

METHOD IT MUST FOLLOW (from my HCI chapter, ISO/IEC 9126-4 usability metrics):
- Effectiveness: task completion rate (binary: 1 = completed, 0 = not completed) and number of errors per task.
- Efficiency: task time = end time - start time, counted only for successfully completed tasks.
- Satisfaction: after each task the Single Ease Question (SEQ, stored 1 to 5, shown to the tester as five faces); after the session SUS (10 items), PSSUQ (16 items), plus my PSM1 satisfaction statements.
- Evaluation with users = usability test + questionnaire (alpha test = developer, peers, supervisor; beta test = real target users).
- Evaluation without users = heuristic evaluation with Nielsen's 10 heuristics and the 0 to 4 severity scale.
- Survey good practice: clear simple language, mixed question types (rating scales and open-ended), pilot first, time the responses, segment the results by demographics.

PHASE 1: ENTRY POINT, CONSENT, PARTICIPANT PROFILE
1. Settings > new section "Help improve Keihi" with tiles: "Quick feedback", "Usability test", "Expert review". Use the existing settings tile style.
2. Feature switch: `const kUserTestingEnabled = true;` in lib/config/feature_flags.dart. When false, all of this is hidden and nothing is sent.
   Also `kIncludePssuq = false` (off by default to keep the test short; turning it on adds an optional skippable page).
3. Consent card first, plain English, same style as the Privacy screen: what is collected (ratings, task results, times, comments);
   NOT collected (receipts, images, amounts, name, email); used only for my final year project report, shown as totals;
   taking part is voluntary and you can stop at any time. Button "I agree and continue". Store consent locally with the date.
4. Participant code: the tester NEVER types or sees a code. There is no code screen. Generate it silently: "T" + 4 random characters from the alphabet
   ABCDEFGHJKMNPQRSTUVWXYZ23456789 (no confusing 0, O, 1, I, L), for example TK7M2. Store it locally and attach it to every response in that session.
   Do NOT store uid, name or email in the feedback documents.
   Because I will hand my phone to several testers, the final thank-you screen has a small secondary button "Next person". It clears the code, the "About you" answers
   and the consent flag, so the next person sees the consent card again and gets a fresh code. The tester's own app data is not touched.
   In the researcher screen, show the code with the date and time so I can match a response to a person from my own notes.
5. Optional "About you" card, asked once, 3 chip rows on ONE screen with a big Skip button: who you are (Student / Working / Self-employed / Other),
   age group (Under 25 / 25 and above), who is testing (Me alone / With someone watching). The tester group (Alpha or Beta) is set by me in feature_flags.dart
   (`kTesterGroup = 'beta'`), not asked. Attach these to each response so I can segment the results.

PHASE 2: USABILITY TEST (the main tool, in this order)
A. Task test. The 5 tasks from my PSM1 plan, as a checklist:
   (1) Register a new account (2) Scan a receipt with the camera (3) Verify and save the extracted data
   (4) View the ledger and expense categories (5) Edit the profile and set a monthly budget.
   Each task is a card with a plain instruction (for example "Scan a receipt"). "Start" silently records the start time, a tiny pulsing dot shows it is running (no clock),
   "I'm done" stops it. The start time must survive leaving the screen to do the task in the app (store it). Then ask 3 quick taps, auto-advancing:
   a) "How did it go?" I did it / I did it with help / I couldn't do it.
   b) "Did you get stuck?" No / A little / Yes. Store as mistakes 0, 1, 2 (the researcher screen reports it as "stuck level", not as a count).
   c) "How was it?" five faces from very hard to very easy (store 1 to 5; this is the single ease question).
   d) Optional comment with a Skip button, max 200 characters.
   Task 1 needs a fresh account: if the tester is already signed in, let them mark it "Skip (already registered)" and exclude it from the rates.
   Do not change any existing screen to detect completion. It is self-reported or observer-reported on purpose.
B. Satisfaction questions, one per screen (see the simplicity rules), all text in one strings file. The statements below are the ORIGINAL wording for scoring reference;
   show shorter everyday versions to the tester. Five word labels per question, stored internally as 1 to 5:
   Part 1, my PSM1 statements, Strongly Disagree to Strongly Agree:
     1 The application is easy to use and navigate.
     2 The receipt scanning process is fast and convenient.
     3 The OCR extraction results are accurate and readable.
     4 The AI-suggested expense category is correct most of the time.
     5 The financial ledger dashboard is clear and informative.
     6 The application reduces my effort in tracking expenses.
     7 I would use this application regularly to track my expenses.
     8 Overall, I am satisfied with the Keihi application.
   Part 2, the 10 usability statements (wording from my course sample, "website" replaced by "app"). Keep which ones are negative (the even numbers) so the scoring stays valid,
   but show the plain-word buttons only:
     1 I think that I would like to use this app frequently.
     2 I found this app unnecessarily complex.
     3 I thought this app was easy to use.
     4 I think that I would need assistance to be able to use this app.
     5 I found the various functions in this app were well integrated.
     6 I thought there was too much inconsistency in this app.
     7 I would imagine that most people would learn to use this app very quickly.
     8 I found this app very cumbersome/awkward to use.
     9 I felt very confident using this app.
     10 I needed to learn a lot of things before I could get going with this app.
   Part 3, PSSUQ (ONLY if kIncludePssuq; skipped entirely by default), seven faces or dots with word labels at the two ends only, plus "Not applicable",
     stored as 1 (Strongly Agree) to 7 (Strongly Disagree), and a visible "Skip this part" button:
     1 Overall, I am satisfied with how easy it is to use this system.
     2 It was simple to use this system.
     3 I was able to complete the tasks and scenarios quickly using this system.
     4 I felt comfortable using this system.
     5 It was easy to learn to use this system.
     6 I believe I could become productive quickly using this system.
     7 The system gave error messages that clearly told me how to fix problems.
     8 Whenever I made a mistake using the system, I could recover easily and quickly.
     9 The information (such as online help, on-screen messages, and other documentation) provided with this system was clear.
     10 It was easy to find the information I needed.
     11 The information was effective in helping me complete the tasks and scenarios.
     12 The organization of information on the system screens was clear.
     13 The interface of this system was pleasant.
     14 I liked using the interface of this system.
     15 This system has all the functions and capabilities I expect it to have.
     16 Overall, I am satisfied with this system.
     (In the UI, say "this app" instead of "this system".)
   Part 4, open questions, one per screen, all optional with Skip: "What did you like most?", "What was confusing or frustrating?", "What would you add or change?"
   No time estimate numbers on screen; just the progress bar. Target under 5 minutes in total.
C. Quick feedback tile: 1 to 5 emoji rating, a category chip (Scanning, Ledger, Budget, Tax relief, Ask Keihi, Currency, Design, Other),
   optional comment (max 300 characters), Send, then a friendly thank-you state.

SCORING (compute in code and store the raw answers plus the computed values):
- SUS (from my course sample): sum odd items, subtract 5; sum even items, compute 25 minus that sum; add both; multiply by 2.5 (0 to 100).
  Interpretation text: 70 or greater is adequate usability (from my course material). Also show the label "Average benchmark is about 68".
- PSSUQ: mean of the answered items (N.A. excluded). Overall = items 1 to 16, SYSUSE (System Usefulness) = items 1 to 6,
  INFOQUAL (Information Quality) = items 7 to 12, INTERQUAL (Interface Quality) = items 13 to 16. Lower is better; show "1 = best, 7 = worst".
- Satisfaction % (PSM1 formula) = total score / maximum possible score x 100.
- Task completion rate = tasks completed without help / tasks attempted x 100 (strict). Also show the lenient rate (with help counted as completed).
- Mean task time over successfully completed tasks only. Mean SEQ per task. Mean stuck level per task (0 = not stuck, 2 = very stuck), and the share of tasks where the tester was not stuck.

PHASE 3: EXPERT REVIEW (heuristic evaluation, Nielsen's 10 heuristics, for evaluators without users)
Based on the Nielsen Norman Group workbook layout. Header fields: Evaluator code, Date (auto), Product (Keihi, fixed), Task or screen focus (optional text).
For each of the 10 heuristics show its name, the short description, and the two to four guiding questions below. For each heuristic the evaluator can
tick "No issue found" or add one or more issues. An issue has: screen (Home, Scan, Review, Ledger, Budget, Tax relief, Currency, Ask Keihi, Profile,
Settings, Privacy, Sign in, Other), issue text (max 300), severity, recommendation (max 300).
Severity scale (from my course): 0 = No usability problem, 1 = Cosmetic problem only (fix if extra time), 2 = Minor usability problem (low priority),
3 = Major usability problem (high priority), 4 = Usability catastrophe (must fix before release).
The 10 heuristics (put all text in the strings file):
 1 Visibility of System Status: keep users informed through appropriate feedback within a reasonable time. Does the design clearly communicate its state? Is feedback presented quickly after user actions?
 2 Match Between System and the Real World: use words and concepts familiar to the user, follow real-world conventions. Will users be familiar with the terminology? Do the controls follow real-world conventions?
 3 User Control and Freedom: a clearly marked emergency exit. Can users go back a step? Are exit links easily discoverable? Can users cancel an action? Is undo supported?
 4 Consistency and Standards: the same words or actions mean the same thing; follow platform conventions. Does the design follow industry conventions? Are visual treatments used consistently?
 5 Error Prevention: prevent problems before they happen. Does the design prevent slips with helpful constraints? Does it warn users before risky actions?
 6 Recognition Rather Than Recall: minimise memory load. Is important information kept visible? Does the design offer help in context?
 7 Flexibility and Efficiency of Use: shortcuts for expert users. Are there accelerators such as touch gestures? Is content personalised for individual users?
 8 Aesthetic and Minimalist Design: no irrelevant or rarely needed information. Is the visual design focused on the essentials? Have distracting elements been removed?
 9 Help Users Recognize, Diagnose, and Recover from Errors: plain-language messages that precisely indicate the problem and suggest a solution. Does the design offer a solution that fixes the error immediately?
 10 Help and Documentation: help that is easy to search and available in context at the moment the user needs it.

PHASE 4: STORAGE AND SECURITY
1. Firestore top-level collection `userTesting`. Documents have these fields only: type (quick | usability | heuristic), participantCode, createdAt (server timestamp),
   appVersion, deviceModel (a short string, no unique IDs), the optional profile fields, and the answers.
   No uid, no email, no receipt data.
2. Works offline: Firestore queues the write. Show "Saved, will send when you are online" if offline.
3. Write the Firestore security rules snippet to docs/user-testing-rules.md (do NOT deploy anything):
   authenticated users may CREATE only, with field validation (allowed keys, string length limits, type is one of the three, ratings within range, severity 0 to 4);
   no client update or delete; read only for my own account using the placeholder `YOUR_UID_HERE`.
   Give the exact steps to publish the rules in the Firebase console and where to put my uid.
4. Client-side limit: max 20 submissions per day per device.

PHASE 5: RESEARCHER RESULTS SCREEN (Chapter 4 numbers ready to copy)
1. Tile "Results (researcher)" shown ONLY when the signed-in uid equals `kResearcherUid` in feature_flags.dart (placeholder I will fill in;
   it is not a secret, the Firestore rules are the real protection). Reads userTesting.
2. Filters: all / Alpha / Beta, and by who you are, age group and alone or watched (the demographic segmentation from the survey chapter).
3. Usability results: number of participants; mean SUS with pass or fail against 70; PSSUQ overall and the three subscale means;
   satisfaction mean (out of 5) and percent with target 4.0; per-statement means; per task: completion rate (strict and lenient), mean time, mean stuck level (0 to 2),
   mean ease; the open comments list. Simple bars in the existing chart style, no new chart package.
4. Heuristic results: number of evaluators; for each of the 10 heuristics the number of issues, the mean and the maximum severity, and the top issues;
   an "all issues sorted by severity" list with the recommendations.
5. "Chapter 4 tables" view with copy-ready plain text for: (a) Task | Completion rate | Mean time | Mean stuck level | Mean ease;
   (b) Metric | Target | Result | Pass or Fail (SUS >= 70, satisfaction >= 4.0, task completion >= 80%);
   (c) Heuristic | Issues found | Max severity | Main issue | Recommendation.
6. "Share as CSV" with the raw rows (reuse the existing export or share code if there is one).

PHASE 6: GENTLE IN-CONTEXT PROMPT
After the user's 3rd successful scan show ONE dismissible bottom sheet: "How was scanning?" with a 1 to 5 emoji rating and "Maybe later".
Max once per 14 days, never after the tester has submitted, never when kUserTestingEnabled is false. It sends a quick feedback document with category Scanning.

RULES
- Use the existing theme, the three-colour rule (one accent fill for the main action only), motion presets and widgets.
  No new packages unless you truly need one; if so tell me why.
- All user-facing strings in one strings file so I can translate them to Bahasa Melayu later.
- Accessibility: tap targets at least 48 dp, semantic labels on rating buttons, works with large font size and on a small screen.
- No API keys or secrets anywhere.
- Tests: SUS scoring (all 3s gives 50, best answers give 100, worst give 0); PSSUQ subscale means including N.A. items; satisfaction percent;
  completion rate (strict and lenient); mean time counting successful tasks only; the severity aggregation; the CSV builder; the participant code generator (format, no ambiguous characters, new code after "Next person").

REGRESSION CHECKLIST (verify in code and tests, and list the results):
scan a normal receipt, edit and save, delete and undo, open an old receipt, dashboard total unchanged, log out and in, second account isolation,
every old Settings screen still opens, the app works with kUserTestingEnabled = false (no feedback UI anywhere), offline start still works.

FINISH
Run flutter analyze and flutter test and fix anything you broke. Update CLAUDE.md in one line. Commit on this branch.
Report: the changed files, how to test on my phone, the steps to publish the rules and to fill in YOUR_UID_HERE and kResearcherUid,
and any decision you took that I should check. Do not push or merge.
