// First-run intro: three swipeable pages (scan, AI reads it, track and claim tax relief), shown once per account.
import 'package:flutter/material.dart';
import '../../services/repo.dart';
import '../../theme/keihi_theme.dart';
import '../../widgets/mascot.dart';
import '../../widgets/motion.dart';

/// Whether the intro has been shown on this account: the optional profile field `onboardingDone`. Missing (older
/// accounts and new ones) means not shown yet.
bool onboardingDone(Map<String, dynamic>? profile) => profile?['onboardingDone'] == true;

class _Slide {
  final MascotExpression mood;
  final IconData icon;
  final String title, body;
  const _Slide(this.mood, this.icon, this.title, this.body);
}

const _slides = [
  _Slide(MascotExpression.wink, Icons.document_scanner_outlined, 'Scan a receipt',
      'Take a photo, pick one from your gallery or import a PDF. Keihi reads the text on your phone.'),
  _Slide(MascotExpression.reading, Icons.auto_awesome_outlined, 'AI reads it for you',
      'AI picks out the store, date, items and total, and Keihi checks the numbers add up. You check everything before saving.'),
  _Slide(MascotExpression.happy, Icons.account_balance_rounded, 'Track and claim tax relief',
      'See where your money goes each month, and keep your tax relief items together for your yearly return.'),
];

/// Opens the intro as a full-screen page. Finishing or skipping it (or going back) records it as shown.
Future<void> showIntro(BuildContext context) => Navigator.of(context).push(PageRouteBuilder<void>(
      fullscreenDialog: true,
      transitionDuration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : Motion.medium,
      pageBuilder: (_, _, _) => const IntroPage(),
      transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
    ));

class IntroPage extends StatefulWidget {
  /// Called once when the intro is finished, skipped or closed. By default it saves `onboardingDone: true`.
  final VoidCallback? onDone;
  const IntroPage({super.key, this.onDone});

  @override
  State<IntroPage> createState() => _IntroPageState();
}

class _IntroPageState extends State<IntroPage> {
  final _pages = PageController();
  int _page = 0;
  bool _saved = false;

  bool get _last => _page == _slides.length - 1;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  /// Records that the intro was shown (once; not awaited, so it also works offline).
  void _markDone() {
    if (_saved) return;
    _saved = true;
    (widget.onDone ?? () => Repo.saveProfile({'onboardingDone': true}))();
  }

  void _next() {
    if (_last) {
      Navigator.of(context).pop();
    } else if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(_page + 1);
    } else {
      _pages.nextPage(duration: Motion.medium, curve: Motion.curve);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final brand = context.brand;
    final reduce = MediaQuery.disableAnimationsOf(context);
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _markDone();
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(children: [
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.all(Space.s),
                // Keeps its space on the last page, so the layout doesn't jump.
                child: Visibility(
                  visible: !_last,
                  maintainSize: true,
                  maintainAnimation: true,
                  maintainState: true,
                  child: TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Skip')),
                ),
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pages,
                onPageChanged: (i) => setState(() => _page = i),
                children: [for (final s in _slides) _SlideView(s)],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.l, Space.m, Space.l, Space.l),
              child: Column(children: [
                Semantics(
                  label: 'Page ${_page + 1} of ${_slides.length}',
                  child: ExcludeSemantics(
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      for (var i = 0; i < _slides.length; i++)
                        AnimatedContainer(
                          duration: reduce ? Duration.zero : Motion.medium,
                          curve: Motion.curve,
                          margin: const EdgeInsets.symmetric(horizontal: Space.xs),
                          width: i == _page ? 24 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: i == _page ? cs.primary : cs.outlineVariant,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                    ]),
                  ),
                ),
                const SizedBox(height: Space.l),
                PressScale(
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                          backgroundColor: brand.fill, foregroundColor: brand.onFill, minimumSize: const Size(48, 56)),
                      onPressed: _next,
                      child: Text(_last ? 'Get started' : 'Next'),
                    ),
                  ),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _SlideView extends StatelessWidget {
  final _Slide slide;
  const _SlideView(this.slide);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final brand = context.brand;
    final tt = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: Space.l),
      child: Column(children: [
        const SizedBox(height: Space.l),
        // The mascot on a soft brand-coloured circle, with a small badge for the step.
        SizedBox.square(
          dimension: 200,
          child: Stack(alignment: Alignment.center, children: [
            DecoratedBox(
              decoration: BoxDecoration(
                  shape: BoxShape.circle, gradient: LinearGradient(colors: brand.hero, begin: Alignment.topLeft)),
              child: const SizedBox.square(dimension: 200),
            ),
            Mascot(size: 128, expression: slide.mood),
            Positioned(
              right: 12,
              bottom: 12,
              child: ExcludeSemantics(
                child: CircleAvatar(
                  radius: 26,
                  backgroundColor: cs.surface,
                  child: Icon(slide.icon, color: cs.primary, size: 28),
                ),
              ),
            ),
          ]),
        ),
        const SizedBox(height: Space.xl),
        Text(slide.title, textAlign: TextAlign.center, style: tt.headlineSmall),
        const SizedBox(height: Space.m),
        Text(slide.body, textAlign: TextAlign.center, style: tt.bodyLarge?.copyWith(color: cs.onSurfaceVariant)),
        const SizedBox(height: Space.l),
      ]),
    );
  }
}
