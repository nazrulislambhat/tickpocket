import 'package:flutter_test/flutter_test.dart';
import 'package:tickpocket/core/card_designs.dart';

void main() {
  test('every card design has a unique id and non-empty fields', () {
    final ids = <String>{};
    for (final d in kCardDesigns) {
      expect(ids.add(d.id), isTrue, reason: 'duplicate id: ${d.id}');
      expect(d.label.trim(), isNotEmpty, reason: d.id);
      expect(d.issuer.trim(), isNotEmpty, reason: d.id);
      expect(d.keywords, isNotEmpty, reason: d.id);
      expect(findCardDesignById(d.id)?.id, d.id);
    }
    expect(kCardDesigns.length, greaterThanOrEqualTo(100));
  });

  test('matches popular Indian credit cards accurately', () {
    expect(matchCardDesign('HDFC Millennia')?.id, 'hdfc-millennia');
    expect(matchCardDesign('hdfc regalia gold')?.id, 'hdfc-regalia-gold');
    expect(matchCardDesign('HDFC Infinia')?.id, 'hdfc-infinia');
    expect(matchCardDesign('IDFC Millennia')?.id, 'idfc-millennia');
    expect(matchCardDesign('Amazon Pay ICICI')?.id, 'icici-amazon-pay');
    expect(matchCardDesign('SBI Cashback')?.id, 'sbi-cashback');
    expect(matchCardDesign('Axis Magnus')?.id, 'axis-magnus');
    expect(matchCardDesign('Amex Platinum Travel')?.id, 'amex-plat-travel');
    expect(matchCardDesign('OneCard')?.id, 'onecard');
    expect(matchCardDesign('Scapia')?.id, 'scapia');
    expect(matchCardDesign('Swiggy HDFC')?.id, 'hdfc-swiggy');
    expect(matchCardDesign('Tata Neu Infinity')?.id, 'hdfc-tata-neu-infinity');
  });

  test('falls back to issuer, then colour, then null', () {
    expect(matchCardDesign('HDFC Business')?.id, 'bank-hdfc');
    expect(matchCardDesign('Blue card')?.id, 'color-blue');
    expect(matchCardDesign('Green card')?.id, 'color-green');
    expect(matchCardDesign('Coral card')?.id, 'color-coral');
    expect(matchCardDesign('My wallet'), isNull);
    expect(matchCardDesign('   '), isNull);
  });

  test('search returns exact cards first and filters by words', () {
    final defaults = searchCardDesigns('');
    expect(defaults, isNotEmpty);
    expect(defaults.every((d) => d.priority == 3), isTrue);

    final hdfc = searchCardDesigns('hdfc');
    expect(hdfc.any((d) => d.id == 'hdfc-millennia'), isTrue);
    expect(hdfc.any((d) => d.id == 'hdfc-infinia'), isTrue);
  });
}
