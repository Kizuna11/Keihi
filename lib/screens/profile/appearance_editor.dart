// The Appearance screen's draft: what changed since the saved settings, Discard, Apply, and what to preview app-wide.
import '../../theme/appearance.dart';

/// Holds the saved settings (from the profile) and the draft being edited. No Flutter or Firestore, so it is
/// easy to test.
class AppearanceEditor {
  AppearanceSettings saved;
  AppearanceSettings draft;

  /// Applied but not yet back from the profile stream. Counted as saved, so the changes bar goes at once.
  AppearanceSettings? _applied;

  AppearanceEditor(this.saved) : draft = saved;

  /// The settings the draft is compared with: the applied ones while they are on their way, else the saved ones.
  AppearanceSettings get baseline => _applied ?? saved;

  /// One line per changed setting, e.g. "Theme color: Indigo to Pink".
  List<String> get changes => draft.changesFrom(baseline);
  int get changeCount => changes.length;
  bool get hasChanges => changeCount > 0;

  /// What the whole app should show instead of the saved settings, or null for the saved settings. An applied
  /// draft stays previewed until the profile has it, so the app never flicks back to the old look.
  AppearanceSettings? get preview => draft == saved ? null : draft;

  void edit(AppearanceSettings Function(AppearanceSettings d) change) => draft = change(draft);

  /// Back to the saved (or just applied) settings.
  void discard() => draft = baseline;

  /// Returns the values to save. The draft becomes the baseline straight away.
  Map<String, dynamic> apply() {
    _applied = draft;
    return draft.toProfile();
  }

  /// The profile changed (this Apply arrived, or another change). An untouched draft follows it.
  void savedChanged(AppearanceSettings next) {
    final untouched = draft == baseline;
    saved = next;
    if (_applied == next) _applied = null;
    if (untouched && _applied == null) draft = next;
  }
}
