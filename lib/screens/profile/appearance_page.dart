// UC09: Appearance (from Settings): a live preview, dark mode, theme colour, text size and UI style, with Discard, Review and Apply.
import 'dart:async';
import 'package:flutter/material.dart';
import '../../models/constants.dart';
import '../../services/repo.dart';
import '../../theme/appearance.dart';
import '../../theme/keihi_theme.dart';
import '../../widgets/category_style.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/large_title.dart';
import '../../widgets/motion.dart';
import '../../widgets/settings_group.dart';
import '../../widgets/sheet.dart';
import '../../widgets/sun_moon_toggle.dart';
import 'appearance_editor.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/skeleton.dart';

/// Reads the saved settings from the signed-in user's profile and shows [AppearanceView].
class AppearancePage extends StatefulWidget {
  const AppearancePage({super.key});

  @override
  State<AppearancePage> createState() => _AppearancePageState();
}

class _AppearancePageState extends State<AppearancePage> {
  // One subscription for the page's life, so a rebuild never drops the draft back to a loading state.
  final _profile = Repo.profile();

  @override
  Widget build(BuildContext context) => StreamBuilder<Map<String, dynamic>>(
        stream: _profile,
        builder: (c, s) => s.hasData
            ? AppearanceView(saved: AppearanceSettings.fromProfile(s.data), save: Repo.saveProfile)
            : Scaffold(appBar: AppBar(), body: const ListSkeleton(rows: 4)),
      );
}

/// Every change previews at once across the app ([appearancePreview]); nothing is saved until Review > Apply.
class AppearanceView extends StatefulWidget {
  final AppearanceSettings saved;
  final Future<void> Function(Map<String, dynamic>) save;
  final ValueNotifier<AppearanceSettings?>? preview; // the app-wide preview; tests pass their own
  const AppearanceView({super.key, required this.saved, required this.save, this.preview});

  @override
  State<AppearanceView> createState() => _AppearanceViewState();
}

class _AppearanceViewState extends State<AppearanceView> {
  late final _editor = AppearanceEditor(widget.saved);
  ValueNotifier<AppearanceSettings?> get _preview => widget.preview ?? appearancePreview;

  /// The preview is read by the app above this page, so it is changed outside a build (a microtask).
  void _publish() {
    final p = _editor.preview;
    scheduleMicrotask(() => _preview.value = p);
  }

  void _edit(AppearanceSettings Function(AppearanceSettings d) change) {
    setState(() => _editor.edit(change));
    _publish();
  }

  void _discard() {
    setState(_editor.discard);
    _publish();
  }

  @override
  void didUpdateWidget(AppearanceView old) {
    super.didUpdateWidget(old);
    if (old.saved != widget.saved) {
      _editor.savedChanged(widget.saved);
      _publish();
    }
  }

  @override
  void dispose() {
    // Leaving always shows the saved settings again (a discarded or applied draft).
    final preview = _preview;
    scheduleMicrotask(() => preview.value = null);
    super.dispose();
  }

  Future<void> _review() async {
    final apply = await showKeihiSheet<bool>(
      context,
      builder: (c) => SheetBody(
        icon: Icons.palette_outlined,
        title: 'Review changes',
        body: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final line in _editor.changes)
            Padding(
              padding: const EdgeInsets.only(bottom: Space.s),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2, right: Space.s),
                  child: Icon(Icons.check_circle_outline, size: 20, color: Theme.of(c).colorScheme.primary),
                ),
                Expanded(child: Text(line)),
              ]),
            ),
        ]),
        actions: [
          FilledButton(onPressed: () => confirmSheet(c, true), child: const Text('Apply')),
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Keep editing')),
        ],
      ),
    );
    if (apply != true || !mounted) return;
    final values = _editor.apply();
    setState(() {});
    _publish();
    showSnack(context, 'Appearance saved');
    await widget.save(values);
  }

  /// Back with unsaved changes: ask first. Discard reverts the preview, then leaves.
  Future<void> _confirmLeave() async {
    final discard = await confirmDialog(context,
        title: 'Discard changes?',
        body: 'Your appearance changes have not been applied.',
        confirmLabel: 'Discard',
        destructive: true);
    if (!discard || !mounted) return;
    _discard();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final d = _editor.draft;
    final dark = d.mode == ThemeMode.dark ||
        (d.mode == ThemeMode.system && MediaQuery.platformBrightnessOf(context) == Brightness.dark);
    return PopScope(
      canPop: !_editor.hasChanges,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: LargeTitlePage(
        title: 'Appearance',
        subtitle: 'Every change previews instantly.',
        bottomBar: _ChangesBar(count: _editor.changeCount, onDiscard: _discard, onReview: _review),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(Space.m, 0, Space.m, Space.l),
            child: _PreviewCard(),
          ),
          SettingsGroup(children: [
            ThemeModeRow(dark: dark, onChanged: (v) => _edit((d) => d.copyWith(mode: v ? ThemeMode.dark : ThemeMode.light))),
            // Kept from the old System choice: follow the phone's own light or dark setting.
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Match phone', style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: const Text("Follow the phone's light or dark setting"),
              value: d.mode == ThemeMode.system,
              onChanged: (v) => _edit((d) => d.copyWith(
                  mode: v ? ThemeMode.system : (dark ? ThemeMode.dark : ThemeMode.light))),
            ),
          ]),
          _Label('Theme color', trailing: d.color),
          _Swatches(selected: d.color, onSelected: (c) => _edit((d) => d.copyWith(color: c))),
          const _Label('Text size'),
          _TextSizes(selected: d.textSize, onSelected: (s) => _edit((d) => d.copyWith(textSize: s))),
          const _Label('UI style'),
          _UiStyles(selected: d.style, onSelected: (s) => _edit((d) => d.copyWith(style: s))),
        ],
      ),
    );
  }
}

/// A small uppercase label, with the chosen value on the right in the accent colour.
class _Label extends StatelessWidget {
  final String text;
  final String? trailing;
  const _Label(this.text, {this.trailing});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final style = Theme.of(context).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700, letterSpacing: 1.1);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.l, 0, Space.l, Space.s),
      child: Row(children: [
        Expanded(child: Semantics(header: true, child: Text(text.toUpperCase(), style: style?.copyWith(color: cs.onSurfaceVariant)))),
        if (trailing != null) Text(trailing!, style: style?.copyWith(color: cs.primary, letterSpacing: 0)),
      ]),
    );
  }
}

/// A mock Keihi month total and receipt row, drawn with the current (previewed) theme.
class _PreviewCard extends StatelessWidget {
  const _PreviewCard();

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final brand = context.brand;
    return Semantics(
      label: 'Preview of a receipt and month total',
      excludeSemantics: true,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            padding: const EdgeInsets.all(Space.m),
            decoration: BoxDecoration(gradient: LinearGradient(colors: brand.hero)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('This month', style: tt.labelLarge?.copyWith(color: brand.onHero)),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: AmountText(1248.60, style: tt.headlineMedium?.copyWith(color: brand.heroNumber)),
              ),
            ]),
          ),
          ListTile(
            leading: const CategoryAvatar('Food'),
            title: const Text('Kedai Runcit Aman', maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: const Text('Food · Today'),
            trailing: AmountText(12.50, style: tt.titleMedium),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.m, 0, Space.m, Space.m),
            child: Align(
              alignment: Alignment.centerRight,
              child: IgnorePointer(child: FilledButton(onPressed: () {}, child: const Text('Save'))),
            ),
          ),
        ]),
      ),
    );
  }
}

/// The accent colours; the chosen one has a ring and a check. Each is a 48 dp target.
class _Swatches extends StatelessWidget {
  final String selected;
  final ValueChanged<String> onSelected;
  const _Swatches({required this.selected, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.m, 0, Space.m, Space.l),
      child: Wrap(spacing: Space.xs, runSpacing: Space.xs, children: [
        for (final e in kThemeColors.entries)
          Semantics(
            button: true,
            selected: e.key == selected,
            label: '${e.key} theme color',
            excludeSemantics: true,
            child: InkWell(
              key: ValueKey('swatch-${e.key}'),
              customBorder: const CircleBorder(),
              onTap: () => onSelected(e.key),
              child: SizedBox.square(
                dimension: 52,
                child: Center(
                  child: Container(
                    width: 48,
                    height: 48,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: e.key == selected ? cs.primary : Colors.transparent, width: 2.5),
                    ),
                    child: DecoratedBox(
                      decoration: BoxDecoration(color: e.value, shape: BoxShape.circle),
                      child: e.key == selected
                          ? Icon(Icons.check,
                              size: 20, color: e.value.computeLuminance() > 0.4 ? KeihiColors.charcoal : Colors.white)
                          : null,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

/// Four "Aa" tiles, each drawn a little bigger than the one before.
class _TextSizes extends StatelessWidget {
  final TextSize selected;
  final ValueChanged<TextSize> onSelected;
  const _TextSizes({required this.selected, required this.onSelected});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(Space.m, 0, Space.m, Space.l),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (i, s) in TextSize.values.indexed) ...[
              if (i > 0) const SizedBox(width: Space.s),
              Expanded(
                child: _Choice(
                  selected: s == selected,
                  label: s.label,
                  semantics: 'Text size ${s.label}',
                  onTap: () => onSelected(s),
                  child: SizedBox(
                    height: 40,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      // Fixed sizes, so the four stay in order whatever the current text size is.
                      child: Text('Aa', textScaler: TextScaler.noScaling, style: TextStyle(fontSize: 14 + 4.0 * i, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ),
              ),
            ],
          ]),
        ),
      );
}

/// Rounded, Soft and Crisp, each with a tiny card and button in that style.
class _UiStyles extends StatelessWidget {
  final UiStyle selected;
  final ValueChanged<UiStyle> onSelected;
  const _UiStyles({required this.selected, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final b = Theme.of(context).brightness;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.m, 0, Space.m, Space.l),
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, s) in UiStyle.values.indexed) ...[
            if (i > 0) const SizedBox(width: Space.s),
            Expanded(
              child: _Choice(
                selected: s == selected,
                label: s.label,
                semantics: 'UI style ${s.label}',
                onTap: () => onSelected(s),
                // Half-size corners of that style: the shape reads without the tile getting big.
                child: SizedBox(
                  height: 56,
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Container(
                      width: 56,
                      height: 28,
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(s.m / 2),
                        border: s == UiStyle.soft ? null : Border.all(color: cs.outlineVariant),
                        boxShadow: s == UiStyle.soft
                            ? [BoxShadow(color: b == Brightness.light ? const Color(0x263F3D3B) : const Color(0x80000000), blurRadius: 8, offset: const Offset(0, 3))]
                            : null,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      width: 36,
                      height: 10,
                      decoration: BoxDecoration(
                          color: cs.primary, borderRadius: BorderRadius.circular(s == UiStyle.crisp ? s.s / 2 : 5)),
                    ),
                  ]),
                ),
              ),
            ),
          ],
        ]),
      ),
    );
  }
}

/// One selectable tile (text size, UI style): a picture, its name and a ring when chosen.
class _Choice extends StatelessWidget {
  final bool selected;
  final String label, semantics;
  final VoidCallback onTap;
  final Widget child;
  const _Choice({required this.selected, required this.label, required this.semantics, required this.onTap, required this.child});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: semantics,
      excludeSemantics: true,
      child: PressScale(
        child: Material(
          color: selected ? cs.secondaryContainer : cs.surfaceContainerLow,
          shape: RoundedRectangleBorder(
              borderRadius: Radii.small,
              side: BorderSide(color: selected ? cs.primary : cs.outlineVariant, width: selected ? 2 : 1)),
          child: InkWell(
            onTap: onTap,
            customBorder: RoundedRectangleBorder(borderRadius: Radii.small),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: Space.s, horizontal: Space.xs),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  child,
                  const SizedBox(height: Space.xs),
                  Text(label,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: selected ? cs.onSecondaryContainer : cs.onSurface,
                          fontWeight: selected ? FontWeight.w700 : FontWeight.w500)),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "● 2 changes   Discard   [Review]", sliding up from the bottom while there are unsaved changes.
class _ChangesBar extends StatelessWidget {
  final int count;
  final VoidCallback onDiscard, onReview;
  const _ChangesBar({required this.count, required this.onDiscard, required this.onReview});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final reduce = MediaQuery.disableAnimationsOf(context);
    return AnimatedSwitcher(
      duration: reduce ? Duration.zero : Motion.medium,
      switchInCurve: Motion.curve,
      transitionBuilder: (child, a) =>
          SizeTransition(sizeFactor: a, alignment: Alignment.topCenter, child: FadeTransition(opacity: a, child: child)),
      child: count == 0
          ? const SizedBox(key: ValueKey('none'), width: double.infinity)
          : Container(
              key: const ValueKey('bar'),
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.light ? cs.surface : cs.surfaceContainerLow,
                boxShadow: Shadows.floating(Theme.of(context).brightness),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(Space.l, Space.s, Space.m, Space.s),
                  child: Row(children: [
                    Container(width: 8, height: 8, decoration: BoxDecoration(color: cs.primary, shape: BoxShape.circle)),
                    const SizedBox(width: Space.s),
                    Expanded(
                      child: Semantics(
                        liveRegion: true,
                        child: Text(count == 1 ? '1 change' : '$count changes',
                            style: Theme.of(context).textTheme.titleSmall),
                      ),
                    ),
                    TextButton(onPressed: onDiscard, child: const Text('Discard')),
                    const SizedBox(width: Space.xs),
                    FilledButton(onPressed: onReview, child: const Text('Review')),
                  ]),
                ),
              ),
            ),
    );
  }
}
