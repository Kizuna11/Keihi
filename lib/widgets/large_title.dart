// A page with a large title and subtitle that collapses into a small centred title in the app bar on scroll (Settings, Appearance, Privacy).
import 'package:flutter/material.dart';
import '../theme/keihi_theme.dart';

class LargeTitlePage extends StatefulWidget {
  final String title, subtitle;
  final List<Widget> children;

  /// Pinned under the list, e.g. Appearance's changes bar. It sits above the system navigation inset.
  final Widget? bottomBar;
  final List<Widget>? actions;

  /// Optional, e.g. to scroll a chat to its newest message. The page makes its own otherwise.
  final ScrollController? controller;
  const LargeTitlePage(
      {super.key,
      required this.title,
      required this.subtitle,
      required this.children,
      this.bottomBar,
      this.actions,
      this.controller});

  @override
  State<LargeTitlePage> createState() => _LargeTitlePageState();
}

class _LargeTitlePageState extends State<LargeTitlePage> {
  late final _scroll = widget.controller ?? ScrollController();
  final _header = GlobalKey();
  final _collapsed = ValueNotifier(false);

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_update);
  }

  /// The small title shows once the large one has mostly scrolled under the app bar (its height is measured, so
  /// this holds at every text size).
  void _update() {
    final h = _header.currentContext?.size?.height ?? 64;
    _collapsed.value = _scroll.offset > h * 0.6;
  }

  @override
  void dispose() {
    _scroll.removeListener(_update);
    if (widget.controller == null) _scroll.dispose();
    _collapsed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final reduce = MediaQuery.disableAnimationsOf(context);
    return Scaffold(
      body: CustomScrollView(controller: _scroll, slivers: [
        SliverAppBar(
          pinned: true,
          centerTitle: true,
          actions: widget.actions,
          title: ValueListenableBuilder<bool>(
            valueListenable: _collapsed,
            // The large title below is the page's heading for screen readers; the small one only repeats it.
            builder: (c, collapsed, _) => ExcludeSemantics(
              child: AnimatedOpacity(
                opacity: collapsed ? 1 : 0,
                duration: reduce ? Duration.zero : Motion.short,
                child: Text(widget.title),
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            key: _header,
            padding: const EdgeInsets.fromLTRB(Space.l, 0, Space.l, Space.l),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Semantics(header: true, child: Text(widget.title, style: tt.headlineLarge)),
              const SizedBox(height: Space.xs),
              Text(widget.subtitle, style: tt.bodyLarge?.copyWith(color: cs.onSurfaceVariant)),
            ]),
          ),
        ),
        SliverList.list(children: widget.children),
        SliverPadding(
            padding: EdgeInsets.only(bottom: (widget.bottomBar == null ? MediaQuery.paddingOf(context).bottom : 0) + Space.l)),
      ]),
      bottomNavigationBar: widget.bottomBar,
    );
  }
}
