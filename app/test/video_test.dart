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
import 'package:gjithcka/menaxhimi.dart';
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

const nenshkrimiArta = <List<(double, double)>>[[(0.0800,0.8000),(0.0839,0.7837),(0.0889,0.7632),(0.0948,0.7389),(0.1015,0.7115),(0.1087,0.6817),(0.1163,0.6500),(0.1242,0.6171),(0.1321,0.5835),(0.1400,0.5500),(0.1483,0.5139),(0.1573,0.4734),(0.1669,0.4300),(0.1767,0.3854),(0.1864,0.3412),(0.1959,0.2989),(0.2049,0.2602),(0.2130,0.2267),(0.2200,0.2000),(0.2260,0.1788),(0.2313,0.1610),(0.2360,0.1467),(0.2402,0.1359),(0.2438,0.1288),(0.2471,0.1256),(0.2500,0.1263),(0.2526,0.1310),(0.2550,0.1400),(0.2570,0.1542),(0.2584,0.1740),(0.2594,0.1985),(0.2600,0.2270),(0.2604,0.2587),(0.2606,0.2926),(0.2609,0.3280),(0.2613,0.3641),(0.2620,0.4000),(0.2627,0.4394),(0.2633,0.4848),(0.2638,0.5341),(0.2643,0.5848),(0.2649,0.6347),(0.2657,0.6815),(0.2667,0.7228),(0.2681,0.7564),(0.2700,0.7800),(0.2725,0.7923),(0.2758,0.7951),(0.2795,0.7904),(0.2835,0.7802),(0.2875,0.7667),(0.2914,0.7519),(0.2949,0.7378),(0.2979,0.7264),(0.3000,0.7200)],[(0.1300,0.5600),(0.1345,0.5572),(0.1401,0.5534),(0.1467,0.5489),(0.1541,0.5439),(0.1623,0.5386),(0.1711,0.5333),(0.1804,0.5283),(0.1901,0.5238),(0.2000,0.5200),(0.2111,0.5168),(0.2239,0.5138),(0.2378,0.5111),(0.2522,0.5086),(0.2665,0.5064),(0.2800,0.5044),(0.2922,0.5027),(0.3024,0.5012),(0.3100,0.5000)],[(0.3300,0.5200),(0.3311,0.5352),(0.3325,0.5571),(0.3343,0.5837),(0.3362,0.6127),(0.3382,0.6421),(0.3402,0.6696),(0.3421,0.6932),(0.3437,0.7107),(0.3450,0.7200),(0.3459,0.7207),(0.3464,0.7148),(0.3467,0.7037),(0.3468,0.6886),(0.3470,0.6709),(0.3472,0.6519),(0.3477,0.6328),(0.3486,0.6151),(0.3500,0.6000),(0.3518,0.5859),(0.3540,0.5706),(0.3565,0.5548),(0.3592,0.5390),(0.3621,0.5237),(0.3652,0.5096),(0.3684,0.4973),(0.3717,0.4872),(0.3750,0.4800),(0.3786,0.4753),(0.3825,0.4723),(0.3867,0.4711),(0.3910,0.4716),(0.3953,0.4738),(0.3994,0.4778),(0.4034,0.4835),(0.4069,0.4909),(0.4100,0.5000),(0.4125,0.5123),(0.4144,0.5284),(0.4159,0.5474),(0.4172,0.5681),(0.4184,0.5894),(0.4196,0.6104),(0.4210,0.6298),(0.4228,0.6467),(0.4250,0.6600),(0.4276,0.6713),(0.4306,0.6825),(0.4337,0.6930),(0.4370,0.7019),(0.4405,0.7087),(0.4441,0.7126),(0.4477,0.7129),(0.4514,0.7089),(0.4550,0.7000),(0.4587,0.6852),(0.4624,0.6647),(0.4663,0.6396),(0.4702,0.6110),(0.4742,0.5798),(0.4781,0.5470),(0.4821,0.5138),(0.4861,0.4811),(0.4900,0.4500),(0.4940,0.4182),(0.4983,0.3834),(0.5026,0.3470),(0.5069,0.3101),(0.5112,0.2739),(0.5152,0.2396),(0.5189,0.2084),(0.5222,0.1815),(0.5250,0.1600),(0.5273,0.1428),(0.5294,0.1282),(0.5311,0.1163),(0.5325,0.1075),(0.5336,0.1021),(0.5344,0.1004),(0.5349,0.1026),(0.5351,0.1090),(0.5350,0.1200),(0.5344,0.1371),(0.5332,0.1607),(0.5315,0.1896),(0.5295,0.2225),(0.5274,0.2580),(0.5252,0.2948),(0.5231,0.3316),(0.5214,0.3671),(0.5200,0.4000),(0.5188,0.4323),(0.5175,0.4664),(0.5163,0.5015),(0.5152,0.5365),(0.5143,0.5706),(0.5137,0.6030),(0.5136,0.6326),(0.5140,0.6585),(0.5150,0.6800),(0.5167,0.6974),(0.5191,0.7120),(0.5220,0.7237),(0.5254,0.7327),(0.5291,0.7391),(0.5330,0.7430),(0.5370,0.7443),(0.5410,0.7433),(0.5450,0.7400),(0.5489,0.7330),(0.5529,0.7216),(0.5570,0.7067),(0.5613,0.6893),(0.5656,0.6705),(0.5702,0.6511),(0.5749,0.6323),(0.5798,0.6149),(0.5850,0.6000),(0.5909,0.5866),(0.5978,0.5732),(0.6054,0.5600),(0.6131,0.5473),(0.6206,0.5354),(0.6274,0.5244),(0.6332,0.5147),(0.6375,0.5065),(0.6400,0.5000),(0.6404,0.4950),(0.6390,0.4910),(0.6363,0.4881),(0.6325,0.4866),(0.6280,0.4863),(0.6231,0.4874),(0.6183,0.4900),(0.6138,0.4942),(0.6100,0.5000),(0.6064,0.5081),(0.6024,0.5188),(0.5981,0.5315),(0.5939,0.5457),(0.5899,0.5608),(0.5863,0.5763),(0.5833,0.5917),(0.5811,0.6064),(0.5800,0.6200),(0.5799,0.6336),(0.5807,0.6486),(0.5822,0.6641),(0.5844,0.6795),(0.5870,0.6940),(0.5900,0.7070),(0.5933,0.7178),(0.5966,0.7257),(0.6000,0.7300),(0.6036,0.7305),(0.6078,0.7279),(0.6124,0.7226),(0.6172,0.7151),(0.6222,0.7058),(0.6270,0.6952),(0.6317,0.6837),(0.6361,0.6718),(0.6400,0.6600),(0.6436,0.6458),(0.6470,0.6274),(0.6504,0.6067),(0.6535,0.5850),(0.6564,0.5641),(0.6591,0.5456),(0.6614,0.5309),(0.6634,0.5219),(0.6650,0.5200),(0.6659,0.5268),(0.6660,0.5416),(0.6656,0.5622),(0.6648,0.5868),(0.6640,0.6134),(0.6633,0.6400),(0.6631,0.6646),(0.6636,0.6853),(0.6650,0.7000),(0.6671,0.7101),(0.6696,0.7183),(0.6724,0.7244),(0.6757,0.7286),(0.6794,0.7309),(0.6837,0.7311),(0.6885,0.7294),(0.6939,0.7257),(0.7000,0.7200),(0.7067,0.7111),(0.7140,0.6985),(0.7219,0.6830),(0.7303,0.6655),(0.7392,0.6469),(0.7487,0.6281),(0.7587,0.6102),(0.7691,0.5938),(0.7800,0.5800),(0.7920,0.5679),(0.8053,0.5563),(0.8196,0.5452),(0.8344,0.5348),(0.8493,0.5254),(0.8637,0.5170),(0.8773,0.5099),(0.8895,0.5042),(0.9000,0.5000),(0.9097,0.4961),(0.9197,0.4916),(0.9293,0.4874),(0.9380,0.4845),(0.9453,0.4837),(0.9507,0.4859),(0.9537,0.4921),(0.9536,0.5032),(0.9500,0.5200),(0.9429,0.5451),(0.9330,0.5788),(0.9204,0.6189),(0.9053,0.6629),(0.8879,0.7085),(0.8685,0.7533),(0.8473,0.7951),(0.8243,0.8314),(0.8000,0.8600),(0.7730,0.8816),(0.7425,0.8991),(0.7093,0.9130),(0.6742,0.9237),(0.6381,0.9319),(0.6019,0.9381),(0.5662,0.9429),(0.5320,0.9466),(0.5000,0.9500),(0.4687,0.9518),(0.4363,0.9508),(0.4037,0.9478),(0.3717,0.9433),(0.3412,0.9379),(0.3130,0.9322),(0.2878,0.9270),(0.2665,0.9227),(0.2500,0.9200)],[(0.4600,0.3600),(0.4654,0.3580),(0.4724,0.3553),(0.4807,0.3522),(0.4901,0.3487),(0.5001,0.3450),(0.5104,0.3411),(0.5207,0.3372),(0.5307,0.3335),(0.5400,0.3300),(0.5493,0.3265),(0.5593,0.3228),(0.5696,0.3189),(0.5799,0.3150),(0.5899,0.3113),(0.5993,0.3078),(0.6076,0.3047),(0.6146,0.3020),(0.6200,0.3000)]];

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
    final kolltuk = File('test/kolltuk.jpg').readAsBytesSync(), kutia = File('assets/foto/kutia.png').readAsBytesSync(), png = File('test/produkti.jpg').readAsBytesSync();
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

      await nis(t, 'paneli_tel', tel, const Ekipi());
      await prit(t, 1);
      await prek(t, find.textContaining('Nr. 148'), pas: 2);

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
      await prek(t, find.text('14').last, pas: .5);
      await prek(t, find.text('Në rregull'), pas: 1.2);
      for (final (h, k) in hapa) {
        koha = k;
        await rreshqit(t, dl, 1200, s: .3);
        shenja(h);
        await prek(t, find.textContaining('Vendos: '), pas: .5);
        await rreshqit(t, dl, 1200, s: .5);
        await prit(t, 1.6);
        if (h == 'depot') {
          await rreshqit(t, dl, 1200, s: .3);
          shenja('foto');
          await prek(t, find.text('Shto foto nga depoja'), pas: 1.2);
        }
      }

      // Fatura.
      koha = DateTime(2027, 2, 13, 11, 10);
      await rreshqit(t, dl, 1200, s: .4);
      shenja('fatura');
      await prek(t, find.text('Bëje faturën'), pas: 2.2);
      shenja('nenshkrimi');
      await prek(t, find.text('Nënshkruan marrësi'), pas: .8);
      final r = t.getRect(find.byKey(const ValueKey('nenshkrimi')));
      for (final v in nenshkrimiArta) {
        Offset o((double, double) p) => r.topLeft + Offset(p.$1 * r.width, p.$2 * r.height);
        final g = await t.startGesture(o(v.first));
        for (var i = 1; i < v.length; i++) {
          await g.moveTo(o(v[i]));
          if (i % 4 == 0) await kuadri(t);
        }
        await g.up();
        await prit(t, .1);
      }
      await prit(t, .4);
      await prek(t, find.text('Nënshkruaj dhe vulose'), pas: 2.6);
      shenja('e vulosur');
      await prek(t, find.text('Printo'), pas: .8);
      await klienti.rifresko();
      await nis(t, 'fatura_klientit', tel, const Porosia(148));
      await rreshqit(t, find.byType(ListView).first, 1400, s: 1);
      await prek(t, find.textContaining('E vulosur dhe'), pas: 2.4);

      // 6. Kodi.
      await prefs.setString('prove', prefs.getString('prove')!.replaceAll(RegExp(r',"fatura":\{[^}]*\}'), ''));
      klienti = Klienti(prefs);
      koha = hapa[2].$2;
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
      await prek(t, find.textContaining('Blerim').first, pas: 2.6);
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
      Finder fusha(String l) => find.ancestor(of: find.text(l), matching: find.byType(TextField));
      await shkruaj(t, fusha('NUI'), '000000000', hap: .034);
      await shkruaj(t, fusha('Adresa'), 'Prishtinë, Kosovë', hap: .034);
      FocusManager.instance.primaryFocus?.unfocus();
      await prit(t, .3);
      await rreshqit(t, find.byType(Cilesimet), 1000, s: .8);
      shenja('fjalekalimi');
      await shkruaj(t, fusha('Fjalëkalimi i tashëm'), 'fjalekalimi', hap: .034);
      await shkruaj(t, fusha('Fjalëkalimi i ri, së paku 10 shenja'), 'fjalekalimi-i-ri', hap: .034);
      await shkruaj(t, fusha('Shkruaje prapë të riun'), 'fjalekalimi-i-ri', hap: .034);
      FocusManager.instance.primaryFocus?.unfocus();
      await prit(t, .2);
      await prek(t, find.text('Ndërro fjalëkalimin'), pas: 2);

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
