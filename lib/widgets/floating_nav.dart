// Floating rounded navigation pill (Ledger, Profile) with a larger raised Scan button in the centre.
import 'package:flutter/material.dart';
import '../theme/keihi_theme.dart';
import 'coin_pop.dart';
import 'motion.dart';

/// Same three destinations as the old bottom bar: 0 Ledger, 1 Scan, 2 Profile.
/// Its height includes the raised Scan button, so a Scaffold with `extendBody: true` gives pages the right bottom
/// padding (MediaQuery.padding.bottom) to scroll their last item clear of it.
class FloatingNav extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  const FloatingNav({super.key, required this.selectedIndex, required this.onSelected});

  static const _pillHeight = 64.0, _scanSize = 64.0;

  /// Every label sits this far above the pill's bottom edge, so all three share one baseline.
  static const labelBottom = Space.s, labelHeight = 16.0, _labelGap = 2.0;

  /// How far the Scan circle rises above the pill: it ends just above the labels, so its own label is never
  /// covered.
  static const _raise = _scanSize - (_pillHeight - labelBottom - labelHeight - _labelGap);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: Space.m),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Space.l),
        child: SizedBox(
          height: _pillHeight + _raise,
          child: Stack(alignment: Alignment.bottomCenter, children: [
            // The pill. Only it and the Scan button take taps; the space beside the raised button passes through.
            Container(
              height: _pillHeight,
              decoration: BoxDecoration(
                color: dark ? cs.surfaceContainerHigh : cs.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(_pillHeight / 2),
                boxShadow: Shadows.floating(Theme.of(context).brightness),
                border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.6)),
              ),
              child: Row(children: [
                Expanded(
                    // The coin from a save lands here when the month total isn't on screen (see CoinPop).
                    child: CoinTarget(
                      slot: CoinSlot.nav,
                      child: _NavItem(
                          icon: Icons.receipt_long_outlined,
                          selectedIcon: Icons.receipt_long,
                          label: 'Ledger',
                          selected: selectedIndex == 0,
                          onTap: () => onSelected(0)),
                    )),
                // Under the raised button: its label, on the same baseline as the others. Tapping it opens Scan
                // too, so the whole slot is a target (the button itself carries the label for screen readers).
                SizedBox(
                  width: _scanSize + Space.l,
                  child: ExcludeSemantics(
                    child: InkWell(
                      onTap: () => onSelected(1),
                      customBorder: const StadiumBorder(),
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: labelBottom),
                        child: Align(
                            alignment: Alignment.bottomCenter, child: _Label('Scan', selected: selectedIndex == 1)),
                      ),
                    ),
                  ),
                ),
                Expanded(
                    child: _NavItem(
                        icon: Icons.person_outline,
                        selectedIcon: Icons.person,
                        label: 'Profile',
                        selected: selectedIndex == 2,
                        onTap: () => onSelected(2))),
              ]),
            ),
            Positioned(
              top: 0,
              child: _ScanButton(size: _scanSize, selected: selectedIndex == 1, onTap: () => onSelected(1)),
            ),
          ]),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon, selectedIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _NavItem(
      {required this.icon, required this.selectedIcon, required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        // Bottom-aligned like the Scan slot, so the three labels share one baseline.
        child: Padding(
          padding: const EdgeInsets.only(bottom: FloatingNav.labelBottom),
          child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
            AnimatedContainer(
              duration: Motion.medium,
              curve: Motion.curve,
              padding: const EdgeInsets.symmetric(horizontal: Space.m, vertical: Space.xs),
              decoration: BoxDecoration(
                color: selected ? cs.secondaryContainer : Colors.transparent,
                borderRadius: Radii.medium,
              ),
              child: Icon(selected ? selectedIcon : icon,
                  size: 22, color: selected ? cs.onSecondaryContainer : cs.onSurfaceVariant),
            ),
            const SizedBox(height: FloatingNav._labelGap),
            _Label(label, selected: selected),
          ]),
        ),
      ),
    );
  }
}

/// A destination's name. It shrinks rather than overflowing the pill at very large font sizes.
class _Label extends StatelessWidget {
  final String text;
  final bool selected;
  const _Label(this.text, {required this.selected});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      height: FloatingNav.labelHeight,
      child: FittedBox(
        child: Text(text,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: selected ? cs.onSurface : cs.onSurfaceVariant,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600)),
      ),
    );
  }
}

/// The larger round Scan button in the brand fill, raised above the pill.
class _ScanButton extends StatelessWidget {
  final double size;
  final bool selected;
  final VoidCallback onTap;
  const _ScanButton({required this.size, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final brand = context.brand;
    return Semantics(
      button: true,
      selected: selected,
      label: 'Scan',
      excludeSemantics: true,
      child: PressScale(
        scale: 0.92,
        child: AnimatedContainer(
          duration: Motion.medium,
          curve: Motion.curve,
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: Shadows.floating(Theme.of(context).brightness),
            // A ring in the page colour separates the button from the pill; it turns dark when Scan is the open tab.
            border: Border.all(color: selected ? cs.onSurface : cs.surface, width: 3),
          ),
          child: Material(
            color: brand.fill,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Icon(Icons.document_scanner, color: brand.onFill, size: 28),
            ),
          ),
        ),
      ),
    );
  }
}
