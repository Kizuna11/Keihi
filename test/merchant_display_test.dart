// Tests for the display-only merchant name tidying: spacing, title case, and abbreviations kept as written.
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/utils/format.dart';
import 'package:keihi/utils/merchant_display.dart';

void main() {
  test('trims and collapses spaces', () {
    expect(displayMerchant('  tesco    extra  '), 'Tesco Extra');
    expect(displayMerchant('TESCO\tEXTRA\n'), 'Tesco Extra');
  });

  test('title case for all-caps and all-lowercase words', () {
    expect(displayMerchant('TESCO EXTRA'), 'Tesco Extra');
    expect(displayMerchant('starbucks coffee'), 'Starbucks Coffee');
    expect(displayMerchant('THE CHICKEN RICE SHOP'), 'The Chicken Rice Shop'); // short ordinary words too
    expect(displayMerchant('MID-VALLEY MEGAMALL'), 'Mid-Valley Megamall');
    expect(displayMerchant("MCDONALD'S"), "Mcdonald's"); // no capital after an apostrophe
  });

  test('keeps all-caps abbreviations: KFC, SDN. BHD., (M), 7-ELEVEN', () {
    expect(displayMerchant('KFC'), 'KFC');
    expect(displayMerchant('KFC HOLDINGS (MALAYSIA) SDN. BHD.'), 'KFC Holdings (Malaysia) SDN. BHD.');
    expect(displayMerchant('AEON CO. (M) BHD.'), 'Aeon CO. (M) BHD.');
    expect(displayMerchant('7-ELEVEN MALAYSIA SDN BHD'), '7-ELEVEN Malaysia SDN BHD');
    expect(displayMerchant('MR DIY'), 'MR DIY');
  });

  test('keeps mixed case and numbers as written', () {
    expect(displayMerchant("McDonald's"), "McDonald's");
    expect(displayMerchant('iPhone Store'), 'iPhone Store');
    expect(displayMerchant('99 SPEEDMART'), '99 Speedmart');
  });

  test('storeLabel shows the tidied name and a placeholder for an empty one; the input is not changed', () {
    const stored = '  TESCO   EXTRA ';
    expect(storeLabel(stored), 'Tesco Extra');
    expect(stored, '  TESCO   EXTRA '); // display only
    expect(storeLabel(''), '(no store name)');
    expect(storeLabel('   '), '(no store name)');
  });
}
