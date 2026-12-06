// In-app intro after the native splash on a cold start: the mascot pops in, blinks and winks, then the wordmark fades in.
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../theme/keihi_theme.dart';
import 'mascot.dart';

/// Covers [child] with the intro on the brand yellow (the native splash's colour, so there is no jump) the first
/// time it is built in this process. [child] is built underneath straight away, so the intro never delays
/// loading. It leaves once the app is ready ([markReady]) and the wink has played, after at most 1.5 seconds
/// in total, or at once on a tap. With "reduce animations" on it is a still picture that leaves when ready.
class ColdStartIntro extends StatefulWidget {
  final Widget child;
  const ColdStartIntro({super.key, required this.child});

  /// The sequence: pop in, blink, wink, wordmark. 1.2 s at most, then a short fade out.
  static const sequence = Duration(milliseconds: 1200);

  /// The earliest it leaves (after the wink), so a fast start doesn't flash it.
  static const minimum = Duration(milliseconds: 800);

  /// The latest it leaves, fade included.
  static const maximum = Duration(milliseconds: 1500);

  static final _ready = ValueNotifier(false);
  static bool _shown = false;

  /// Called by the app once the first real screen has what it needs (login state, and the profile if logged in).
  static void markReady() {
    if (_ready.value) return;
    SchedulerBinding.instance.addPostFrameCallback((_) => _ready.value = true);
  }

  /// For tests: behave as a fresh cold start.
  @visibleForTesting
  static void reset() {
    _shown = false;
    _ready.value = false;
  }

  @override
  State<ColdStartIntro> createState() => _ColdStartIntroState();
}

class _ColdStartIntroState extends State<ColdStartIntro> with TickerProviderStateMixin {
  late final _play = AnimationController(vsync: this, duration: ColdStartIntro.sequence);
  late final _out = AnimationController(vsync: this, duration: Motion.medium);
  bool _minPassed = false;
  late bool _visible = !ColdStartIntro._shown;
  Timer? _cap, _min;
  bool _leaving = false;

  // Parts of the sequence, as fractions of [ColdStartIntro.sequence].
  late final _pop = CurvedAnimation(parent: _play, curve: const Interval(0, 0.25, curve: Curves.easeOutBack));
  late final _fadeIn = CurvedAnimation(parent: _play, curve: const Interval(0, 0.12));
  // The painter's blink cycle shuts the eyes between 0.96 and 1, so this blinks once at about 0.4 s.
  late final _blink = _play.drive(Tween(begin: 0.96, end: 1.0).chain(CurveTween(curve: const Interval(0.3, 0.42))));
  late final _wink = CurvedAnimation(parent: _play, curve: const Interval(0.5, 0.65));
  late final _words = CurvedAnimation(parent: _play, curve: const Interval(0.5, 0.75, curve: Curves.easeOut));

  bool get _reduce => MediaQuery.disableAnimationsOf(context);

  @override
  void initState() {
    super.initState();
    if (!_visible) return;
    ColdStartIntro._shown = true;
    ColdStartIntro._ready.addListener(_maybeLeave);
    _cap = Timer(ColdStartIntro.maximum - Motion.medium, _leave);
    _min = Timer(ColdStartIntro.minimum, () {
      _minPassed = true;
      _maybeLeave();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_visible) return;
    if (_reduce) {
      _play.value = 1;
    } else if (!_play.isAnimating && _play.value == 0) {
      _play.forward();
    }
  }

  void _maybeLeave() {
    if (!ColdStartIntro._ready.value) return;
    if (_reduce || _minPassed) _leave();
  }

  void _leave() {
    if (_leaving || !mounted) return;
    _leaving = true;
    _cap?.cancel();
    _min?.cancel();
    void gone() {
      if (mounted) setState(() => _visible = false);
    }

    if (_reduce) {
      gone();
    } else {
      _out.forward().whenComplete(gone);
    }
  }

  @override
  void dispose() {
    ColdStartIntro._ready.removeListener(_maybeLeave);
    _cap?.cancel();
    _min?.cancel();
    _play.dispose();
    _out.dispose();
    _pop.dispose();
    _fadeIn.dispose();
    _wink.dispose();
    _words.dispose();
    super.dispose();
  }

  // The same shape with or without the cover, so [child] is never rebuilt from scratch when the intro leaves:
  // that would drop its state and listen to its streams again (Firebase's auth stream stops for good once its
  // only listener goes, so the app never heard about the login). The Directionality also serves the widgets
  // the app puts above MaterialApp.
  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.ltr,
        child: Stack(fit: StackFit.expand, children: [
          widget.child,
          if (_visible) _cover(context),
        ]),
      );

  Widget _cover(BuildContext context) {
    const words = TextStyle(fontFamily: 'Figtree', color: KeihiColors.charcoal, decoration: TextDecoration.none);
    final textScaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.6);
    return FadeTransition(
      opacity: ReverseAnimation(_out),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _leave,
        child: Semantics(
          label: 'Keihi is starting',
          child: ColoredBox(
            color: KeihiColors.yellow,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.xl),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                FadeTransition(
                  opacity: _fadeIn,
                  child: ScaleTransition(
                    scale: _pop.drive(Tween(begin: 0.6, end: 1.0)),
                    child: ExcludeSemantics(
                      child: RepaintBoundary(
                        child: CustomPaint(
                          size: const Size.square(120),
                          painter: MascotPainter(
                            from: MascotPose.of(MascotExpression.idle),
                            to: MascotPose.of(MascotExpression.wink),
                            morph: _wink,
                            blink: _blink,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: Space.l),
                FadeTransition(
                  opacity: _words,
                  child: ExcludeSemantics(
                    child: Column(children: [
                      Text('Keihi',
                          textScaler: textScaler,
                          style: words.copyWith(fontSize: 40, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
                      const SizedBox(height: Space.xs),
                      Text('Track your spending from receipts',
                          textAlign: TextAlign.center,
                          textScaler: textScaler,
                          style: words.copyWith(fontSize: 16, fontWeight: FontWeight.w500)),
                    ]),
                  ),
                ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
