import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gjithcka/klienti.dart';
import 'package:gjithcka/njoftimet.dart';
import 'package:gjithcka/store.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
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

  test('produktet publikohen, fshihen dhe ruhen', () async {
    final d = klienti.depo;
    expect(() async => d.ruajProduktin(const Artikull('', 'Pa foto', '', null)), throwsA(isA<Gabim>()));
    await d.ruajProduktin(const Artikull('', 'Llambë', '', 4500), foto: Uint8List.fromList([1, 2, 3]));
    await klienti.rifreskoDyqanin();
    expect(klienti.dyqani.produktet.last.emri, 'Llambë');
    final a = klienti.dyqani.produktet.last;
    await d.ruajProduktin(Artikull(a.id, 'Llambë', '', 5000, aktiv: false));
    await klienti.rifreskoDyqanin();
    expect(klienti.dyqani.produktet.length, 5);
    expect((await d.produktet()).last.foto, a.foto);
    await d.fshiProduktin(a.id);
    expect((await d.produktet()).length, 5);
    await d.ruajKontaktin('+38344111222', 'prove');
    klienti = Klienti(await SharedPreferences.getInstance());
    await klienti.rifreskoDyqanin();
    expect(numri(klienti.dyqani.telefoni), '+383 44 111 222');
  });

  test('widget-i e merr porosinë në rrugë', () async {
    await klienti.prefs.setStringList('miat', ['145|x', '142|x', '139|x']);
    await klienti.rifresko();
    expect(Njoftimet.kryesorja(klienti.miat)!.nr, isIn([142, 139]));
    final d = DateTime.now().add(const Duration(days: 12)).toIso8601String().substring(0, 10);
    expect((await klienti.depo.arrin(142, d)).dite, 12);
    expect((await klienti.depo.gjendja(142, 'delivered')).dite, null);
    expect(Njoftimet.kryesorja([]), null);
  });

  test('kodi gjendet si do që shkruhet', () async {
    for (final t in ['GK-7KP2-A142', 'gk7kp2a142', '7kp2 a142']) {
      expect((await klienti.depo.gjurmo(t)).nr, 142);
    }
    expect(() => klienti.depo.gjurmo('GK-0000-0000'), throwsA(isA<Gabim>()));
  });

  test('i njëjti telefon mbetet i njëjti klient', () async {
    final k = {'title': 'Tavolinë', 'qty': 1, 'biz': false, 'container': false, 'link': '', 'note': '', 'name': 'Klient Prove', 'phone': '044000000', 'city': 'Pejë', 'catalog': ''};
    final a = await klienti.dergo(k, null), b = await klienti.dergo({...k, 'phone': '049000000'}, null);
    final l = await klienti.depo.lista();
    expect(l.firstWhere((x) => x.nr == a).celesiKlientit, l.firstWhere((x) => x.nr == b).celesiKlientit);
  });

  test('numri për WhatsApp', () {
    for (final t in ['+383 46 998 000', '0038346998000', '046 998 000', '+38346998000']) {
      expect(numriWhatsApp(t), '38346998000');
    }
  });

  test('fotoja zvogëlohet në JPG', () {
    final b = zvogelo(img.encodePng(img.Image(width: 3000, height: 1500, numChannels: 4)))!;
    final i = img.decodeJpg(b)!;
    expect((i.width, i.height), (1400, 700));
    expect(i.getPixel(5, 5).r, greaterThan(250));
    expect(zvogelo(Uint8List.fromList([1, 2, 3, 4])), null);
  });
}
