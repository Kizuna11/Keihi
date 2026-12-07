// Every home greeting string in one place (edit them here), and the rules that pick the greeting, the subline and the mascot's mood.
import '../utils/format.dart';
import 'txn.dart';

// ---------------------------------------------------------------- the strings
// {name} is the first name (or kGreetingNoName), {n} a number, {amount} money.
const kGreetingNoName = 'there';
const kGreetingMorning = 'Good morning, {name}'; // 05:00 to 11:59
const kGreetingAfternoon = 'Good afternoon, {name}'; // 12:00 to 17:59
const kGreetingEvening = 'Good evening, {name}'; // 18:00 to 21:59
const kGreetingNight = 'Still up, {name}?'; // 22:00 to 04:59

const kSublineOverBudget = '{amount} over this month\'s budget';
const kSublineCloseToBudget = '{n}% of this month\'s budget used';
const kSublineReceiptsToday1 = '1 receipt today';
const kSublineReceiptsToday = '{n} receipts today';
const kSublineStreak = '{n} day streak. Keep it going!';
const kSublineNothingToday = 'No receipts today yet. Tap Scan';
const kSublineNeutral = 'Every receipt counts';
const kSublineNeutralNight = 'Rest well. Your receipts will wait';

// ---------------------------------------------------------------- the rules

enum DayPart { morning, afternoon, evening, night }

/// The part of the day at [t] (device time).
DayPart dayPartOf(DateTime t) {
  final h = t.hour;
  if (h >= 5 && h < 12) return DayPart.morning;
  if (h >= 12 && h < 18) return DayPart.afternoon;
  if (h >= 18 && h < 22) return DayPart.evening;
  return DayPart.night;
}

/// The first name from the profile's name, or "there".
String greetingName(String? name) {
  final n = (name ?? '').trim();
  return n.isEmpty ? kGreetingNoName : n.split(RegExp(r'\s+')).first;
}

String greetingFor(DateTime now, String? name) {
  final template = switch (dayPartOf(now)) {
    DayPart.morning => kGreetingMorning,
    DayPart.afternoon => kGreetingAfternoon,
    DayPart.evening => kGreetingEvening,
    DayPart.night => kGreetingNight,
  };
  return template.replaceAll('{name}', greetingName(name));
}

/// What the subline is about, in priority order (the first that applies wins).
enum SublineKind { overBudget, closeToBudget, receiptsToday, streak, nothingToday, neutral }

/// Days in a row with at least one receipt, ending today, or ending yesterday when there is none yet today.
int receiptStreak(List<Txn> all, DateTime now) {
  final days = {for (final t in all) DateTime(t.date.year, t.date.month, t.date.day)};
  var d = DateTime(now.year, now.month, now.day);
  if (!days.contains(d)) d = DateTime(d.year, d.month, d.day - 1);
  var n = 0;
  while (days.contains(d)) {
    n++;
    d = DateTime(d.year, d.month, d.day - 1);
  }
  return n;
}

/// The subline under the greeting, from data already on the phone (no AI call).
({SublineKind kind, String text}) sublineFor({required List<Txn> all, required double budget, required DateTime now}) {
  final month = all.where((t) => t.date.year == now.year && t.date.month == now.month);
  final spent = month.fold<double>(0, (a, t) => a + t.amount);
  if (budget > 0 && spent > budget) {
    return (kind: SublineKind.overBudget, text: kSublineOverBudget.replaceAll('{amount}', formatMoney(spent - budget)));
  }
  if (budget > 0 && spent >= budget * 0.8) {
    return (
      kind: SublineKind.closeToBudget,
      text: kSublineCloseToBudget.replaceAll('{n}', '${(spent / budget * 100).floor()}')
    );
  }
  final today = all.where((t) => t.date.year == now.year && t.date.month == now.month && t.date.day == now.day).length;
  if (today > 0) {
    return (
      kind: SublineKind.receiptsToday,
      text: today == 1 ? kSublineReceiptsToday1 : kSublineReceiptsToday.replaceAll('{n}', '$today')
    );
  }
  final streak = receiptStreak(all, now);
  if (streak >= 2) return (kind: SublineKind.streak, text: kSublineStreak.replaceAll('{n}', '$streak'));
  if (dayPartOf(now) != DayPart.night) return (kind: SublineKind.nothingToday, text: kSublineNothingToday);
  return (kind: SublineKind.neutral, text: dayPartOf(now) == DayPart.night ? kSublineNeutralNight : kSublineNeutral);
}

/// The mascot's mood for the greeting.
enum GreetingMood { happy, calm, worried, sleepy }

GreetingMood greetingMood(SublineKind kind, DateTime now) {
  if (kind == SublineKind.overBudget) return GreetingMood.worried;
  if (dayPartOf(now) == DayPart.night) return GreetingMood.sleepy;
  if (kind == SublineKind.receiptsToday || kind == SublineKind.streak) return GreetingMood.happy;
  return GreetingMood.calm;
}
