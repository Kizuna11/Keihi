// Build-time switches for the user-testing feature (feedback, usability test, expert review, researcher results).

/// The whole "Help improve Keihi" feature. When false, none of its screens, tiles or prompts show and nothing is sent.
const kUserTestingEnabled = true;

/// Adds the optional 16-statement questionnaire (PSSUQ) after the 10 usability statements. Off to keep the test short.
const kIncludePssuq = false;

/// Shows "Expert review" under Help improve Keihi, for evaluators' phones. Off for normal testers.
const kEvaluatorMode = false;

/// Link to the Google Form that replaces the in-app short test. When it is not empty, "Take the short test" opens
/// it in the phone's browser. Leave it '' to use the in-app short test instead.
const kShortTestFormUrl = '';

/// Which round this build is for: 'alpha' (developer, peers, supervisor) or 'beta' (real target users).
/// Set here by the researcher, never asked; attached to every response.
const kTesterGroup = 'beta';

/// The researcher's Firebase Auth uid: only this account sees "Results (researcher)". Not a secret: the Firestore
/// rules (docs/user-testing-rules.md) are what keep the results private. Set to the researcher's account.
const kResearcherUid = 'abrl8PRn2uM36wB8RZiSh2MYg8z1';

/// Sent with each response. Keep in step with `version:` in pubspec.yaml.
const kAppVersion = '1.0.0+1';

/// At most this many responses a day from one phone.
const kMaxSubmissionsPerDay = 20;
