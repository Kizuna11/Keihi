# User testing feature: progress

Branch: `feat/user-testing` (from `fix/quick-tiles`). Prompt: `docs/prompts/user-testing.md`.
Baseline: `flutter analyze` no issues, `flutter test` 765 passed. Final: no issues, 806 passed.

- [x] Phase 1: entry point (Settings > Help improve Keihi), feature flags, consent, participant code, About you
- [x] Phase 2: usability test (tasks, satisfaction questions, PSSUQ behind a flag, open questions), quick feedback, scoring
- [x] Phase 3: expert review (Nielsen's 10 heuristics, severity 0 to 4)
- [x] Phase 4: storage (userTesting collection, offline note, daily limit), rules snippet in docs/user-testing-rules.md
- [x] Phase 5: researcher results screen, Chapter 4 tables, CSV
- [x] Phase 6: gentle prompt after the 3rd scan
- [x] Finish: analyze, tests, CLAUDE.md line, report

## Decisions
- Phases 1 and 2 share one commit (the consent gate, the strings and the scoring are used by both).
- Tiles: "Quick feedback" (first, highlighted icon tone), "Take the short test" (the usability test), and in Phase 3
  "Expert review" with the subtitle "For evaluators".
- Consent, code and About you are asked before any of the three; About you once per phone; "Change" on the task list
  starts a new tester (consent again, code, About you; unsent task answers cleared).
- Statements (PSM1 and SUS) have no Skip, so SUS stays valid; PSSUQ has "Skip this part"; open questions and the
  task comment have Skip.
- Mean task time counts tasks done alone or with help (both are completed); failed and skipped are left out.
- PSSUQ unanswered (after "Skip this part") is stored as 0, the same as N.A.; both are left out of the means.
- Offline: a send that has not reached the server after 4 s shows "Saved, will send when you are online".
- deviceModel: maker, model and Android version from the existing keihi/share channel (no new package).
- Expert review: a header step (evaluator code, prefilled with the tester code; date; product; optional focus), then
  one heuristic per screen; Next needs "No issue found" or at least one issue. Severity shows its number (0 to 4)
  because evaluators use the course scale; testers never see numbers. The evaluator code is the response's
  participantCode.
- Rules: in docs/user-testing-rules.md as the complete file (existing rules + userTesting); nothing deployed. Issues are capped
  at 30 per review so the rules can check each one's severity.
- Results: filters apply to every card (group, role, age, alone or watched). Chapter 4 tables are tab-separated text
  (pastes into Word or Excel as a table). CSV: one row per quick and usability response, one row per heuristic issue
  (or one "none" row), shared with the same share sheet code as Export PDF. Bars are LinearProgressIndicator in the
  secondary tone (no chart package, no accent fill).
- Scan prompt: counts new non-manual receipts saved on this phone (scan, gallery, share, PDF); shows only for a tester
  who agreed and has a code (no consent, no prompt), from the 3rd scan, at most once in 14 days, never after any send.
  Hooked with one line in review_page.dart's save, after the save and never in its way.

## Simpler tester flow (follow-up)
- [x] Two tiles (Share feedback, Take the short test); Expert review behind kEvaluatorMode
- [x] Share feedback on one screen, no consent, code or profile; self-closing thank-you
- [x] One intro screen replaces consent and the code; random code made on Start, never shown
- [x] Big Start buttons, comments behind "Add a comment" with Skip; PSM1 before SUS; PSSUQ off
- [x] About you on the thank-you (sent from there); Next person
- [x] Strings rewritten short; tests updated (809 passed)
- Decisions: Share feedback stores category "other" (no topic step). The usability response is sent from the
  thank-you screen (Done, Next person or Back), so it can carry About you. A failed send now says
  "Couldn't send this. Please try again later." (it is not kept on the phone).
- firestore.rules is in step with docs/user-testing-rules.md (the complete rules, researcher uid abrl8PRn2uM36wB8RZiSh2MYg8z1); a test checks they match. Not deployed (chore/researcher-uid).
