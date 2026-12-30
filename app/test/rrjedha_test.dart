import 'package:flutter_test/flutter_test.dart';
import 'package:gjithcka/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    klienti = Klienti(await SharedPreferences.getInstance());
  });

  test('shumat lexohen dhe shkruhen si te ne', () {
    expect(euro(290000), '2.900 €');
    expect(euro(11850), '118,50 €');
    expect(euro(129000000), '1.290.000 €');
    expect(cent('2.900'), 290000);
    expect(cent('118,5'), 11850);
    expect(cent('118.50 €'), 11850);
    expect(cent('1.200,50'), 120050);
    expect(cent('abc'), null);
    expect(cent(''), null);
  });

  test('nga kërkesa te dorëzimi', () async {
    final d = klienti.depo;
    final nr = await klienti.dergo(
        {'title': 'Tavolinë', 'qty': 2, 'biz': false, 'container': false, 'link': '', 'note': '', 'name': 'Klient Prove', 'phone': '044000000', 'city': 'Pejë', 'catalog': ''}, null);
    expect(klienti.miat.single.status, 'new');
    expect(() => d.gjendja(nr, 'paid'), throwsA(isA<Gabim>()));
    await d.dergoOferte(nr, const [Oferta(12600), Oferta(11800)], 4200, 3300);
    await klienti.rifresko();
    expect(klienti.presin, 1);
    expect(klienti.miat.single.total(), 19300);
    await klienti.prano(nr, 0);
    expect(klienti.miat.single.total(), 20100);
    for (final s in hapat) {
      await d.gjendja(nr, s);
    }
    await klienti.rifresko();
    expect(klienti.miat.single.dates.keys, containsAll(hapat));
    // Ruhet edhe pas rihapjes.
    klienti = Klienti(await SharedPreferences.getInstance());
    await klienti.rifresko();
    expect(klienti.miat.single.status, 'delivered');
    await klienti.fshi(nr);
    expect(klienti.miat, isEmpty);
  });
}
