// Every user-facing string of the user-testing feature in one place (questionnaires, heuristics, labels), ready to translate.

/// The user-testing texts. Tester-facing text is short, plain and has no numbers, scores or method names.
abstract final class UtText {
  // Settings > Help improve Keihi
  static const section = 'Help improve Keihi';
  static const quickTitle = 'Quick feedback';
  static const quickSubtitle = 'One tap, then Send';
  static const testTitle = 'Take the short test';
  static const testSubtitle = 'Try a few tasks, then answer quick questions';
  static const expertTitle = 'Expert review';
  static const expertSubtitle = 'For evaluators';
  static const resultsTitle = 'Results (researcher)';
  static const resultsSubtitle = 'Totals for your report';

  // Consent
  static const consentTitle = 'Before you start';
  static const consentSubtitle = 'Please read this. It only takes a moment.';
  static const consentGroups = <(String, String)>[
    ('What we collect', 'Your taps on the questions, how each task went, how long tasks took, and any comments you type.'),
    ("What we don't collect", 'No receipts, photos or amounts. No name and no email address.'),
    ('How it is used', 'Only for a final year project report, and only as totals.'),
    ('Your choice', 'Taking part is voluntary. You can stop at any time.'),
  ];
  static const consentAgree = 'I agree and continue';

  // Participant code
  static const codeTitle = 'Your tester code';
  static const codeBody = 'Use the code you were given, for example P01. Letters and digits only.';
  static const codeLabel = 'Tester code';
  static const codeError = 'Use up to 8 letters or digits';
  static const codeContinue = 'Continue';
  static const testingAs = 'Tester';
  static const changeTester = 'Change';
  static const changeTesterTitle = 'Change tester?';
  static const changeTesterBody = 'The next person enters their own code. Unsent task answers on this phone are cleared.';

  // About you
  static const aboutTitle = 'About you';
  static const aboutBody = 'Optional. It helps compare groups.';
  static const roleLabel = 'You are';
  static const roles = <(String, String)>[
    ('student', 'Student'),
    ('working', 'Working'),
    ('selfEmployed', 'Self-employed'),
    ('other', 'Other'),
  ];
  static const ageLabel = 'Age group';
  static const ages = <(String, String)>[('under25', 'Under 25'), ('25plus', '25 and above')];
  static const watchedLabel = 'Who is testing';
  static const watched = <(String, String)>[('alone', 'Me alone'), ('watched', 'With someone watching')];
  static const aboutDone = 'Continue';
  static const skip = 'Skip';

  // Steps
  static String stepOf(int i, int n) => '$i of $n';
  static const back = 'Back';

  // Quick feedback
  static const quickQuestion = 'How is Keihi for you?';
  static const quickFaces = ['Very bad', 'Bad', 'Okay', 'Good', 'Very good'];
  static const quickAbout = 'About';
  static const quickCategories = <(String, String)>[
    ('scanning', 'Scanning'),
    ('ledger', 'Ledger'),
    ('budget', 'Budget'),
    ('taxRelief', 'Tax relief'),
    ('askKeihi', 'Ask Keihi'),
    ('currency', 'Currency'),
    ('design', 'Design'),
    ('other', 'Other'),
  ];
  static const commentHint = 'Anything else? (optional)';
  static const send = 'Send';

  // After sending
  static const thanksTitle = 'Thank you!';
  static const thanksSent = 'Your answers were sent.';
  static const thanksQueued = 'Saved, will send when you are online.';
  static const thanksLater = "Saved on this phone. We'll try sending again later.";
  static const thanksLimit = "That's plenty for today, thank you! Try again tomorrow.";
  static const done = 'Done';

  // Usability test: tasks
  static const tasksTitle = 'Try these tasks';
  static const tasksSubtitle = 'Tap Start, do the task in Keihi, then come back.';
  static const tasks = [
    ('Register a new account', 'Make a new Keihi account with an email and password.'),
    ('Scan a receipt', 'Scan a printed receipt with the camera.'),
    ('Check and save it', 'Check the details Keihi found, fix anything wrong, then save.'),
    ('Look at your spending', 'Open the Ledger and look at your spending by category.'),
    ('Set a monthly budget', 'Edit your profile and set a monthly budget.'),
  ];
  static const start = 'Start';
  static const imDone = "I'm done";
  static const cancel = 'Cancel';
  static const running = 'In progress';
  static const skipRegistered = 'Skip (already registered)';
  static const skipped = 'Skipped';
  static const nextQuestions = 'Next: a few questions';
  static const finishTasksFirst = 'Finish or skip each task first';
  static const outcomeQuestion = 'How did it go?';
  static const outcomes = ['I did it', 'I did it with help', "I couldn't do it"];
  static const stuckQuestion = 'Did you get stuck?';
  static const stuck = ['No', 'A little', 'Yes'];
  static const easeQuestion = 'How was it?';
  static const easeFaces = ['Very hard', 'Hard', 'Okay', 'Easy', 'Very easy'];
  static const taskComment = 'Anything to add about this task?';
  static const next = 'Next';

  // Questionnaire
  static const agree = ['Strongly disagree', 'Disagree', 'Not sure', 'Agree', 'Strongly agree'];

  /// Part 1: the PSM1 satisfaction statements (Strongly disagree to Strongly agree, stored 1 to 5). All positive.
  static const psm1 = [
    'Keihi is easy to use and move around.', // The application is easy to use and navigate.
    'Scanning a receipt is quick and easy.', // The receipt scanning process is fast and convenient.
    'The receipt details it reads are right and clear.', // The OCR extraction results are accurate and readable.
    'The suggested category is usually right.', // The AI-suggested expense category is correct most of the time.
    'The Ledger screen is clear and useful.', // The financial ledger dashboard is clear and informative.
    'Keihi makes tracking my spending less work.', // The application reduces my effort in tracking expenses.
    'I would use Keihi often to track spending.', // I would use this application regularly to track my expenses.
    'Overall, I am happy with Keihi.', // Overall, I am satisfied with the Keihi application.
  ];

  /// Part 2: the 10 usability statements (SUS). Odd items are positive, even items negative: keep that order.
  static const sus = [
    'I would like to use this app often.', // 1 + I think that I would like to use this app frequently.
    'This app is more complicated than it needs to be.', // 2 - I found this app unnecessarily complex.
    'This app was easy to use.', // 3 + I thought this app was easy to use.
    'I would need help to use this app.', // 4 - I think that I would need assistance to be able to use this app.
    'The parts of this app work well together.', // 5 + I found the various functions in this app were well integrated.
    'Too many things in this app felt different.', // 6 - I thought there was too much inconsistency in this app.
    'Most people would learn this app very quickly.', // 7 + I would imagine that most people would learn to use this app very quickly.
    'This app felt awkward to use.', // 8 - I found this app very cumbersome/awkward to use.
    'I felt confident using this app.', // 9 + I felt very confident using this app.
    'I had to learn a lot before I could start.', // 10 - I needed to learn a lot of things before I could get going with this app.
  ];

  /// Part 3 (only with kIncludePssuq): PSSUQ, stored 1 (Strongly agree) to 7 (Strongly disagree), 0 = not applicable.
  static const pssuq = [
    'Overall, this app is easy to use.', // 1 Overall, I am satisfied with how easy it is to use this system.
    'This app was simple to use.', // 2 It was simple to use this system.
    'I finished the tasks quickly with this app.', // 3 I was able to complete the tasks and scenarios quickly using this system.
    'I felt comfortable using this app.', // 4 I felt comfortable using this system.
    'This app was easy to learn.', // 5 It was easy to learn to use this system.
    'I could get things done quickly with it.', // 6 I believe I could become productive quickly using this system.
    'Error messages told me clearly how to fix things.', // 7 The system gave error messages that clearly told me how to fix problems.
    'When I made a mistake, I could fix it easily.', // 8 Whenever I made a mistake using the system, I could recover easily and quickly.
    'The help and on-screen messages were clear.', // 9 The information (such as online help, on-screen messages, and other documentation) provided with this system was clear.
    'It was easy to find what I needed.', // 10 It was easy to find the information I needed.
    'The information helped me finish the tasks.', // 11 The information was effective in helping me complete the tasks and scenarios.
    'The screens were clearly organised.', // 12 The organization of information on the system screens was clear.
    'The app looked pleasant.', // 13 The interface of this system was pleasant.
    "I liked using the app's screens.", // 14 I liked using the interface of this system.
    'This app has all the features I expect.', // 15 This system has all the functions and capabilities I expect it to have.
    'Overall, I am satisfied with this app.', // 16 Overall, I am satisfied with this system.
  ];
  static const pssuqAgree = 'Strongly agree';
  static const pssuqDisagree = 'Strongly disagree';

  /// Screen-reader names of the seven points, from 1 (Strongly agree) to 7 (Strongly disagree).
  static const pssuqPoints = [
    'Strongly agree',
    'Agree',
    'Somewhat agree',
    'Neither agree nor disagree',
    'Somewhat disagree',
    'Disagree',
    'Strongly disagree',
  ];
  static const notApplicable = 'Not applicable';
  static const skipPart = 'Skip this part';

  /// Part 4: open questions, all optional.
  static const open = ['What did you like most?', 'What was confusing or frustrating?', 'What would you add or change?'];
  static const openHint = 'Type here (optional)';
  static const finish = 'Send answers';

  // Scan prompt
  static const scanPromptTitle = 'How was scanning?';
  static const maybeLater = 'Maybe later';

  // Expert review (heuristic evaluation, Nielsen's 10 usability heuristics)
  static const expertIntroTitle = 'Expert review';
  static const expertIntroBody = "Check Keihi against Nielsen's 10 usability heuristics. For each one, tick No issue found or "
      'add the issues you see, with how bad each one is.';
  static const evaluatorCode = 'Evaluator code';
  static const dateLabel = 'Date';
  static const productLabel = 'Product';
  static const productName = 'Keihi';
  static const focusLabel = 'Task or screen focus (optional)';
  static const beginReview = 'Begin';
  static const guidingQuestions = 'Ask yourself';
  static const noIssue = 'No issue found';
  static const addIssue = 'Add an issue';
  static const issueTitle = 'Issue';
  static const screenLabel = 'Screen';
  static const screens = [
    'Home', 'Scan', 'Review', 'Ledger', 'Budget', 'Tax relief', 'Currency', 'Ask Keihi', 'Profile', 'Settings', //
    'Privacy', 'Sign in', 'Other',
  ];
  static const issueText = 'What is the problem?';
  static const severityLabel = 'How bad is it?';
  static const severities = [
    ('No usability problem', ''),
    ('Cosmetic problem only', 'Fix if extra time'),
    ('Minor usability problem', 'Low priority'),
    ('Major usability problem', 'High priority'),
    ('Usability catastrophe', 'Must fix before release'),
  ];
  static const recommendation = 'Recommendation';
  static const saveIssue = 'Save issue';
  static const deleteIssue = 'Remove';
  static const issueNeedsText = 'Describe the problem first';
  static const markOrAdd = 'Tick No issue found or add an issue';
  static const sendReview = 'Send review';

  /// Nielsen's 10 heuristics: name, short description and guiding questions (NN/g workbook layout).
  static const heuristics = <(String, String, List<String>)>[
    ('Visibility of System Status', 'Keep users informed through appropriate feedback within a reasonable time.', [
      'Does the design clearly communicate its state?',
      'Is feedback presented quickly after user actions?',
    ]),
    ('Match Between System and the Real World', 'Use words and concepts familiar to the user, follow real-world conventions.', [
      'Will users be familiar with the terminology?',
      'Do the controls follow real-world conventions?',
    ]),
    ('User Control and Freedom', 'A clearly marked emergency exit.', [
      'Can users go back a step?',
      'Are exit links easily discoverable?',
      'Can users cancel an action?',
      'Is undo supported?',
    ]),
    ('Consistency and Standards', 'The same words or actions mean the same thing; follow platform conventions.', [
      'Does the design follow industry conventions?',
      'Are visual treatments used consistently?',
    ]),
    ('Error Prevention', 'Prevent problems before they happen.', [
      'Does the design prevent slips with helpful constraints?',
      'Does it warn users before risky actions?',
    ]),
    ('Recognition Rather Than Recall', 'Minimise memory load.', [
      'Is important information kept visible?',
      'Does the design offer help in context?',
    ]),
    ('Flexibility and Efficiency of Use', 'Shortcuts for expert users.', [
      'Are there accelerators such as touch gestures?',
      'Is content personalised for individual users?',
    ]),
    ('Aesthetic and Minimalist Design', 'No irrelevant or rarely needed information.', [
      'Is the visual design focused on the essentials?',
      'Have distracting elements been removed?',
    ]),
    ('Help Users Recognize, Diagnose, and Recover from Errors',
        'Plain-language messages that precisely indicate the problem and suggest a solution.', [
      'Does the design offer a solution that fixes the error immediately?',
    ]),
    ('Help and Documentation', 'Help that is easy to search and available in context at the moment the user needs it.', [
      'Is help easy to search?',
      'Is help available in context, when the user needs it?',
    ]),
  ];

  // Researcher results (only the researcher sees these; numbers are fine here)
  static const resultsPageSubtitle = 'Totals from every phone';
  static const filterGroup = 'Group';
  static const filterAll = 'All';
  static const groups = <(String, String)>[('alpha', 'Alpha'), ('beta', 'Beta')];
  static const usabilityResults = 'Usability test';
  static const heuristicResults = 'Expert review';
  static const quickResults = 'Quick feedback';
  static const participants = 'Participants';
  static const evaluators = 'Evaluators';
  static const susLabel = 'SUS score (0 to 100)';
  static const susTarget = '70 or more is adequate usability. Average benchmark is about 68.';
  static const pssuqLabel = 'PSSUQ (1 = best, 7 = worst)';
  static const satisfactionLabel = 'Satisfaction (out of 5, target 4.0)';
  static const perStatement = 'Per statement (mean out of 5)';
  static const perTask = 'Per task';
  static const comments = 'Comments';
  static const noData = 'No responses yet for this filter.';
  static const chapterTables = 'Chapter 4 tables';
  static const shareCsv = 'Share as CSV';
  static const copy = 'Copy';
  static const copied = 'Copied';
  static const loadFailed = "Couldn't load the results. Check the rules and your uid, then try again.";
  static const retry = 'Try again';
  static const allIssues = 'All issues, worst first';
}
