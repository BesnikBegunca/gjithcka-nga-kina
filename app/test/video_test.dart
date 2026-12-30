// Regjistron rrjedhën e vërtetë të aplikacionit kuadër për kuadër, për videon e trajnimit.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gjithcka/klienti.dart';
import 'package:gjithcka/main.dart';
import 'package:gjithcka/paneli.dart';
import 'package:gjithcka/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

const tel = Size(393, 852), mac = Size(1360, 840);
final key = GlobalKey();
final index = <String, dynamic>{};
String clip = '';
int nr = 0;
final hashet = <int, String>{};

Map<String, dynamic> get _c => index[clip] as Map<String, dynamic>;

Future<void> nis(WidgetTester t, String n, Size s, Widget w) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 5));
  t.view
    ..physicalSize = s * 2
    ..devicePixelRatio = 2
    ..padding = s == tel ? const FakeViewPadding(top: 110, bottom: 48) : FakeViewPadding.zero
    ..viewPadding = s == tel ? const FakeViewPadding(top: 110, bottom: 48) : FakeViewPadding.zero;
  clip = n;
  index[n] = {'size': [s.width, s.height], 'frames': <String>[], 'events': <List<Object>>[]};
  await t.pumpWidget(RepaintBoundary(key: key, child: Aplikacioni(home: w)));
  await kuadri(t);
}

Future<void> kuadri(WidgetTester t) async {
  await t.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  await t.pump(const Duration(microseconds: 33333));
  await t.runAsync(() async {
    final img = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
    final raw = (await img.toByteData())!.buffer.asInt32List();
    var h = raw.length;
    for (var i = 0; i < raw.length; i++) {
      h = 0x1fffffff & (h * 31 + raw[i]);
    }
    var f = hashet[h];
    if (f == null) {
      f = '${nr++}'.padLeft(5, '0');
      hashet[h] = f;
      final b = await img.toByteData(format: ui.ImageByteFormat.png);
      await (await File('build/video/f/$f.png').create(recursive: true)).writeAsBytes(b!.buffer.asUint8List());
    }
    img.dispose();
    (_c['frames'] as List).add(f);
  });
}

Future<void> prit(WidgetTester t, double s) async {
  for (var i = 0; i < (s * 30).round(); i++) {
    await kuadri(t);
  }
}

void shenja(String n) => (_c['events'] as List).add([(_c['frames'] as List).length, 'mark', n, 0]);

Future<void> prek(WidgetTester t, Finder f, {double pas = .8}) async {
  final p = t.getCenter(f);
  (_c['events'] as List).add([(_c['frames'] as List).length, 'tap', p.dx, p.dy]);
  final g = await t.startGesture(p);
  await prit(t, .12);
  await g.up();
  await prit(t, pas);
}

Future<void> shkruaj(WidgetTester t, Finder f, String s, {double hap = .05}) async {
  final p = t.getCenter(f);
  (_c['events'] as List).add([(_c['frames'] as List).length, 'tap', p.dx, p.dy]);
  await t.showKeyboard(f);
  await prit(t, .2);
  final n = (t.testTextInput.editingState?['text'] as String? ?? '').isNotEmpty;
  if (n) t.testTextInput.enterText('');
  for (var i = 1; i <= s.length; i++) {
    t.testTextInput.enterText(s.substring(0, i));
    await prit(t, hap);
  }
}

Future<void> rreshqit(WidgetTester t, Finder f, double dy, {double s = .7}) async {
  final sc = t.state<ScrollableState>(find.descendant(of: f, matching: find.byType(Scrollable)).first).position;
  final a = sc.pixels, b = (a + dy).clamp(sc.minScrollExtent, sc.maxScrollExtent), n = (s * 30).round();
  for (var i = 1; i <= n; i++) {
    final u = i / n, e = u < .5 ? 4 * u * u * u : 1 - 4 * (1 - u) * (1 - u) * (1 - u);
    sc.jumpTo(a + (b - a) * e);
    await kuadri(t);
  }
}

void main() {
  testWidgets('regjistrimi', timeout: const Timeout(Duration(minutes: 40)), (t) async {
    await t.runAsync(() async {
      Future<void> font(String f, File p) => (FontLoader(f)..addFont(p.readAsBytes().then((b) => ByteData.sublistView(b)))).load();
      await font('Archivo', File('assets/fonts/Archivo.ttf'));
      await font('MaterialIcons', File('${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'));
    });
    addTearDown(t.view.reset);
    var koha = DateTime(2027, 1, 4, 10, 20);
    tani = () => koha;
    final kolltuk = File('test/kolltuk.jpg').readAsBytesSync(), kutia = File('assets/foto/kutia.png').readAsBytesSync(), png = File('assets/foto/kolltuk.png').readAsBytesSync();
    videoFoto = kolltuk;
    SharedPreferences.setMockInitialValues({'miat': <String>[], 'prove_hyre': true, 'k_name': 'Arta', 'k_mbiemri': 'B.', 'k_phone': '044 000 000', 'k_city': 'Prishtinë'});
    final prefs = await SharedPreferences.getInstance();
    klienti = Klienti(prefs);
    await klienti.rifresko();

    try {
      // 1. Klienti kërkon.
      await nis(t, 'kerkesa', tel, const Kreu());
      await prit(t, 1);
      await rreshqit(t, find.byType(ListView).first, 520, s: 1.2);
      await prit(t, .5);
      await rreshqit(t, find.byType(ListView).first, -520, s: .8);
      await prit(t, .4);
      await prek(t, find.text('Foto'), pas: .9);
      shenja('forma');
      await shkruaj(t, find.byKey(const ValueKey('title')), 'Kolltuk bouclé, i kaltër');
      await prit(t, .4);
      FocusManager.instance.primaryFocus?.unfocus();
      await rreshqit(t, find.byType(Form), 900, s: 1.1);
      shenja('te dhenat');
      for (final (k, x) in [('name', 'Arta'), ('mbiemri', 'B.'), ('phone', '044 000 000'), ('city', 'Prishtinë')]) {
        await shkruaj(t, find.byKey(ValueKey(k)), x, hap: .034);
      }
      FocusManager.instance.primaryFocus?.unfocus();
      await prit(t, .3);
      await prek(t, find.text('Dërgo kërkesën'), pas: 3);
      shenja('kodi');
      await prek(t, find.text('Në rregull'), pas: 1.5);

      // 2. Ekipi e sheh dhe e kthen ofertën.
      await nis(t, 'oferta_ekipi', mac, const Ekipi());
      await prit(t, 1.2);
      final det = find.byType(Detajet), dl = find.descendant(of: det, matching: find.byType(ListView));
      await prek(t, find.textContaining('Nr. 148'), pas: 1.4);
      shenja('klienti');
      await rreshqit(t, dl, 430, s: .9);
      shenja('cmimet');
      Finder fu(int i) => find.descendant(of: det, matching: find.byType(TextField)).at(i);
      await prek(t, find.text('Shto furnitor'), pas: .3);
      await prek(t, find.text('Shto furnitor'), pas: .3);
      var i = 1;
      for (final x in ['Fabrika 1', 'Foshan', '126', 'Fabrika 2', 'Guangzhou', '139', 'Fabrika 3', 'Foshan', '118', '42', '33']) {
        await shkruaj(t, fu(i++), x, hap: .034);
      }
      FocusManager.instance.primaryFocus?.unfocus();
      await rreshqit(t, dl, 700, s: .7);
      await prit(t, .6);
      shenja('totali');
      koha = DateTime(2027, 1, 5, 9, 10);
      await prek(t, find.text('Dërgo ofertën'), pas: 2.4);

      // 3. Klienti e pranon.
      await klienti.rifresko();
      await nis(t, 'pranimi', tel, const Porosia(148));
      await prit(t, 1.6);
      await rreshqit(t, find.byType(ListView).first, 900, s: 1.1);
      await prit(t, 1);
      await prek(t, find.text('Prano ofertën'), pas: 2);

      // 4. Pamja e klientit në secilin hap.
      final para = prefs.getString('prove')!;
      final hapa = [('paid', DateTime(2027, 1, 6, 11)), ('depot', DateTime(2027, 1, 13, 11)), ('transit', DateTime(2027, 1, 20, 11)), ('customs', DateTime(2027, 2, 9, 11)), ('delivered', DateTime(2027, 2, 13, 11))];
      await klienti.depo.arrin(148, '2027-02-14');
      for (final (h, k) in hapa) {
        koha = k;
        await klienti.depo.gjendja(148, h, foto: h == 'depot' ? kutia : null);
        await klienti.rifresko();
        await nis(t, 'hapi_$h', tel, const Porosia(148));
        await prit(t, 3);
      }

      // 5. Ekipi e çon porosinë hap pas hapi.
      await prefs.setString('prove', para);
      klienti = Klienti(prefs);
      videoFoto = kutia;
      koha = hapa[0].$2;
      await klienti.rifresko();
      await nis(t, 'hapat_ekipi', mac, const Ekipi());
      await prek(t, find.text('Dërgesat'), pas: .8);
      await prek(t, find.textContaining('Nr. 148'), pas: .9);
      await rreshqit(t, dl, 1200, s: .8);
      shenja('data');
      await prek(t, find.text('Vendos kur pritet malli'), pas: .9);
      await prek(t, find.byIcon(Icons.chevron_right).last, pas: .7);
      await prek(t, find.text('14').last, pas: .5);
      await prek(t, find.text('Në rregull'), pas: 1.2);
      for (final (h, k) in hapa) {
        koha = k;
        await rreshqit(t, dl, 1200, s: .3);
        shenja(h);
        await prek(t, find.textContaining('Vendos: '), pas: 1.8);
        if (h == 'depot') {
          await rreshqit(t, dl, 1200, s: .3);
          shenja('foto');
          await prek(t, find.text('Shto foto nga depoja'), pas: 1.2);
        }
      }

      // 6. Kodi.
      await klienti.depo.gjendja(148, 'transit');
      koha = DateTime(2027, 1, 24, 11);
      await klienti.rifresko();
      await nis(t, 'kodi', tel, const Kreu());
      await prek(t, find.text('Porositë').last, pas: .8);
      await shkruaj(t, find.byType(TextField).last, 'GK-7KP2-A148', hap: .067);
      await prit(t, .3);
      await prek(t, find.byTooltip('Gjeje porosinë'), pas: 6);

      // 7. Klientët, produktet, cilësimet.
      videoFoto = png;
      await nis(t, 'menaxhimi', mac, const Ekipi());
      await prek(t, find.text('Klientët'), pas: 1);
      shenja('klientet');
      await prek(t, find.textContaining('Arta').first, pas: 2.4);
      await prek(t, find.text('Mbylle'), pas: .5);
      shenja('produktet');
      await prek(t, find.text('Produktet'), pas: .8);
      await prek(t, find.text('Shto produkt'), pas: .7);
      await prek(t, find.byIcon(Icons.add_a_photo_outlined).last, pas: .6);
      final ff = find.descendant(of: find.byType(Dialog), matching: find.byType(TextField));
      await shkruaj(t, ff.at(0), 'Kolltuk bouclé');
      await shkruaj(t, ff.at(1), '193');
      FocusManager.instance.primaryFocus?.unfocus();
      await prit(t, .2);
      await prek(t, find.text('Publiko produktin'), pas: 2);
      shenja('cilesimet');
      await prek(t, find.text('Cilësimet'), pas: .8);
      final cf = find.byType(TextField);
      await shkruaj(t, cf.at(2), 'fjalekalimi', hap: .034);
      await shkruaj(t, cf.at(3), 'fjalekalimi-i-ri', hap: .034);
      await shkruaj(t, cf.at(4), 'fjalekalimi-i-ri', hap: .034);
      FocusManager.instance.primaryFocus?.unfocus();
      await prit(t, .2);
      await prek(t, find.text('Ndërro fjalëkalimin'), pas: 2);

      // 8. Paneli në telefon dhe ballina me produktin e ri.
      await nis(t, 'paneli_tel', tel, const Ekipi());
      await prit(t, 1);
      await prek(t, find.textContaining('Nr. 146'), pas: 2);
      await klienti.rifreskoDyqanin();
      await nis(t, 'ballina', tel, const Kreu());
      await prit(t, .5);
      await rreshqit(t, find.byType(ListView).first, 1400, s: 1.6);
      await prit(t, 1);
    } finally {
      File('build/video/index.json').writeAsStringSync(jsonEncode(index));
    }
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 10));
  });
}
