// Malaysian income tax reliefs (LHDN) that receipt items can be tagged with.

/// A Malaysian personal income tax relief (LHDN) that receipts can count towards.
class Relief {
  final String key; // stored on TxnItem.relief
  final double limit; // RM per year of assessment
  final String covers; // shown in the app and sent to Gemini
  final bool ai; // false: only the user can pick it (Gemini can't tell who the patient is)
  const Relief(this.key, this.limit, this.covers, {this.ai = true});
}

/// Reliefs for year of assessment 2026 (Budget 2026). Check LHDN every year and update this list.
const kReliefYear = 2026;
const kReliefs = [
  Relief('Lifestyle', 2500,
      'Books, e-books, magazines, newspapers; personal computer, laptop, smartphone or tablet; '
      'internet subscription in your name; skill-improvement course fees'),
  Relief('Sports', 1000,
      'Sports equipment; gym membership; entry or rental fees for sports facilities; '
      'sports competition registration; sports training fees'),
  Relief('Medical', 10000,
      'Self, spouse or child: serious illness treatment, fertility treatment, NPRA-registered vaccines (up to RM1,000), '
      'dental treatment, full medical check-up, screening, self-test kits and health monitoring devices (up to RM1,000), '
      'mental health consultation, child learning disability diagnosis and therapy (up to RM10,000)'),
  Relief('Parents medical', 8000,
      'Medical treatment, special needs and carer costs for parents or grandparents (check-up up to RM1,000)',
      ai: false),
  Relief('Disability equipment', 6000,
      'Basic supporting equipment for a disabled self, spouse, child or parent (wheelchair, hearing aid, prosthetics)'),
  Relief('Education', 7000,
      'Your own fees at a recognised institution; upskilling and self-enhancement courses up to RM2,000'),
  Relief('Childcare', 3000,
      'Fees for a registered childcare centre, kindergarten, day care or after-school transit centre (child aged 12 or below)'),
  Relief('Breastfeeding', 1000, 'Breastfeeding equipment such as a breast pump and milk storage (once every 2 years)'),
  Relief('Tourism', 1000,
      'Entrance tickets to tourist attractions, arts and cultural programmes in Malaysia (YA 2026 only)'),
  Relief('EV & home', 2500,
      'EV charging facility installation, rental, purchase or subscription; food waste composting machine or grinder; '
      'home CCTV'),
  Relief('Insurance', 4000, 'Education or medical insurance or takaful premiums'),
];

Relief? reliefOf(String key) {
  for (final r in kReliefs) {
    if (r.key == key) return r;
  }
  return null;
}
