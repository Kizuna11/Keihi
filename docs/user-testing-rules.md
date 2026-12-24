# User testing: Firestore rules

The app writes user-testing responses to the top-level collection `userTesting`. Until these rules are published,
Firestore refuses those writes (the default is deny), so publish them before the first test session. Nothing here has
been deployed.

## What the rules do
- A signed-in user may only **create** a response. Every field is checked: only the allowed keys, `type` is `quick`,
  `usability` or `heuristic`, the tester code is 1 to 8 capital letters or digits, `createdAt` is the server time,
  text fields have length limits, ratings are in range (quick 1 to 5, statements 1 to 5, ease 1 to 5, stuck 0 to 2,
  PSSUQ 0 to 7 with 0 = not applicable) and every issue's severity is 0 to 4 (at most 30 issues; the app stops at 30).
- Nobody can **update** or **delete** a response from the app.
- Only your account can **read** them (the researcher results screen).
- The rules for `users/{uid}` and `reliefs/{year}` are unchanged.

## Publish them (Firebase console)
1. Find your uid: Firebase console > your project > **Authentication** > **Users**. Copy the **User UID** of the
   account you will sign in with as the researcher.
2. Already set: the rules below and `firestore.rules` use the researcher uid `abrl8PRn2uM36wB8RZiSh2MYg8z1`. For another researcher
   account, replace it in both places and in `kResearcherUid` (keep the quotes).
3. Firebase console > **Firestore Database** > **Rules**. Replace everything in the editor with the rules below and
   press **Publish**. (Optional: use **Rules Playground** first, for example a `create` on `userTesting/test` while
   signed in, and a `get` as another user, which must be denied.)
4. In the app, `kResearcherUid` in `lib/config/feature_flags.dart` is already the same uid, so the
   **Results (researcher)** tile shows on that account. The uid is not a secret; these rules are the protection.
5. `firestore.rules` in the project is already the same text as the block below (a test checks they match), so a
   Firebase CLI deploy would publish the same rules. Nothing has been deployed.

## The complete rules (existing rules + user testing)
```
rules_version = '2';
service cloud.firestore {
  match /databases/{db}/documents {
    // Each user can only read and write their own data: the profile users/{uid} (including the optional
    // categoryBudgets, budgetAlertsDismissed and insightDismissed fields) and everything under it:
    // transactions (optional warrantyUntil, currency, originalAmount, fxRate; source may be 'shared' or 'recurring'),
    // stores (learned stores; optional aliases and notSame), insights/{yyyy-MM} (monthly insight text) and recurringDismissed/{storeKey}
    // (monthly bill suggestions closed for a month or marked "Not recurring").
    // A signed-in user can never reach another uid's path, and nothing outside users/{uid} is writable.
    match /users/{uid}/{document=**} {
      allow read, write: if request.auth != null && request.auth.uid == uid;
    }

    // Tax relief rules (reliefs/{year}): any signed-in user can read them; nobody can write them from the app.
    // Update them from the Firebase console or with an admin tool (see README "Tax relief rules").
    match /reliefs/{year} {
      allow read: if request.auth != null;
      allow write: if false;
    }

    // User testing (docs/user-testing-rules.md): signed-in users may only CREATE a response, with checked fields.
    // No update or delete from the app. Only the researcher's account can read them (its uid, from Firebase
    // console > Authentication > Users > User UID; the same as kResearcherUid in lib/config/feature_flags.dart).
    match /userTesting/{id} {
      allow read: if request.auth != null && request.auth.uid == 'abrl8PRn2uM36wB8RZiSh2MYg8z1';
      allow create: if request.auth != null && validTesting(request.resource.data);
      allow update, delete: if false;
    }

    function optStr(d, k, max) {
      return !(k in d) || (d[k] is string && d[k].size() <= max);
    }
    function optNum(d, k, lo, hi) {
      return !(k in d) || (d[k] is number && d[k] >= lo && d[k] <= hi);
    }
    function commonOk(d) {
      return d.type in ['quick', 'usability', 'heuristic']
          && d.participantCode is string && d.participantCode.matches('^[A-Z0-9]{1,8}$')
          && d.createdAt == request.time
          && optStr(d, 'appVersion', 20) && optStr(d, 'deviceModel', 60)
          && (!('group' in d) || d.group in ['alpha', 'beta'])
          && (!('role' in d) || d.role in ['student', 'working', 'selfEmployed', 'other'])
          && (!('ageGroup' in d) || d.ageGroup in ['under25', '25plus'])
          && (!('watched' in d) || d.watched in ['alone', 'watched']);
    }
    function common() {
      return ['type', 'participantCode', 'createdAt', 'appVersion', 'deviceModel', 'group', 'role', 'ageGroup', 'watched'];
    }
    function quickOk(d) {
      return d.keys().hasOnly(common().concat(['rating', 'category', 'comment', 'source']))
          && d.rating is int && d.rating >= 1 && d.rating <= 5
          && d.category in ['scanning', 'ledger', 'budget', 'taxRelief', 'askKeihi', 'currency', 'design', 'other']
          && optStr(d, 'comment', 300)
          && (!('source' in d) || d.source in ['settings', 'scanPrompt']);
    }
    function taskOk(l, i) {
      return l.size() <= i || (l[i] is map
          && l[i].keys().hasOnly(['task', 'outcome', 'stuck', 'ease', 'timeMs', 'comment'])
          && l[i].task is int && l[i].task >= 1 && l[i].task <= 5
          && l[i].outcome in ['done', 'withHelp', 'failed', 'skipped']
          && (!('stuck' in l[i]) || l[i].stuck in [0, 1, 2])
          && (!('ease' in l[i]) || l[i].ease in [1, 2, 3, 4, 5])
          && (!('timeMs' in l[i]) || (l[i].timeMs is int && l[i].timeMs >= 0))
          && (!('comment' in l[i]) || (l[i].comment is string && l[i].comment.size() <= 200)));
    }
    function usabilityOk(d) {
      return d.keys().hasOnly(common().concat(['tasks', 'psm1', 'sus', 'pssuq', 'liked', 'confusing', 'change',
              'susScore', 'satisfactionPct', 'satisfactionMean', 'pssuqOverall', 'sysUse', 'infoQual', 'interQual',
              'completionStrict', 'completionLenient', 'meanTaskTimeS']))
          && d.tasks is list && d.tasks.size() <= 5 && taskOk(d.tasks, 0) && taskOk(d.tasks, 1) && taskOk(d.tasks, 2) && taskOk(d.tasks, 3) && taskOk(d.tasks, 4)
          && d.psm1 is list && d.psm1.size() == 8 && d.psm1.hasOnly([1, 2, 3, 4, 5])
          && d.sus is list && d.sus.size() == 10 && d.sus.hasOnly([1, 2, 3, 4, 5])
          && (!('pssuq' in d) || (d.pssuq is list && d.pssuq.size() == 16 && d.pssuq.hasOnly([0, 1, 2, 3, 4, 5, 6, 7])))
          && optStr(d, 'liked', 300) && optStr(d, 'confusing', 300) && optStr(d, 'change', 300)
          && optNum(d, 'susScore', 0, 100) && optNum(d, 'satisfactionPct', 0, 100) && optNum(d, 'satisfactionMean', 1, 5)
          && optNum(d, 'pssuqOverall', 1, 7) && optNum(d, 'sysUse', 1, 7) && optNum(d, 'infoQual', 1, 7)
          && optNum(d, 'interQual', 1, 7) && optNum(d, 'completionStrict', 0, 100) && optNum(d, 'completionLenient', 0, 100)
          && optNum(d, 'meanTaskTimeS', 0, 86400);
    }
    function issueOk(l, i) {
      return l.size() <= i || (l[i] is map
          && l[i].keys().hasOnly(['heuristic', 'screen', 'text', 'severity', 'recommendation'])
          && l[i].heuristic in [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
          && l[i].screen is string && l[i].screen.size() <= 20
          && l[i].text is string && l[i].text.size() >= 1 && l[i].text.size() <= 300
          && l[i].severity in [0, 1, 2, 3, 4]
          && l[i].recommendation is string && l[i].recommendation.size() <= 300);
    }
    function heuristicOk(d) {
      return d.keys().hasOnly(common().concat(['product', 'date', 'focus', 'noIssue', 'issues', 'maxSeverity']))
          && d.product == 'Keihi'
          && d.date is string && d.date.matches('^[0-9]{4}-[0-9]{2}-[0-9]{2}$')
          && optStr(d, 'focus', 300)
          && d.noIssue is list && d.noIssue.size() <= 10 && d.noIssue.hasOnly([1, 2, 3, 4, 5, 6, 7, 8, 9, 10])
          && d.issues is list && d.issues.size() <= 30 &&
          issueOk(d.issues, 0) &&
          issueOk(d.issues, 1) &&
          issueOk(d.issues, 2) &&
          issueOk(d.issues, 3) &&
          issueOk(d.issues, 4) &&
          issueOk(d.issues, 5) &&
          issueOk(d.issues, 6) &&
          issueOk(d.issues, 7) &&
          issueOk(d.issues, 8) &&
          issueOk(d.issues, 9) &&
          issueOk(d.issues, 10) &&
          issueOk(d.issues, 11) &&
          issueOk(d.issues, 12) &&
          issueOk(d.issues, 13) &&
          issueOk(d.issues, 14) &&
          issueOk(d.issues, 15) &&
          issueOk(d.issues, 16) &&
          issueOk(d.issues, 17) &&
          issueOk(d.issues, 18) &&
          issueOk(d.issues, 19) &&
          issueOk(d.issues, 20) &&
          issueOk(d.issues, 21) &&
          issueOk(d.issues, 22) &&
          issueOk(d.issues, 23) &&
          issueOk(d.issues, 24) &&
          issueOk(d.issues, 25) &&
          issueOk(d.issues, 26) &&
          issueOk(d.issues, 27) &&
          issueOk(d.issues, 28) &&
          issueOk(d.issues, 29)
          && (!('maxSeverity' in d) || d.maxSeverity in [0, 1, 2, 3, 4]);
    }
    function validTesting(d) {
      return commonOk(d) && (
          (d.type == 'quick' && quickOk(d)) ||
          (d.type == 'usability' && usabilityOk(d)) ||
          (d.type == 'heuristic' && heuristicOk(d)));
    }
  }
}
```
