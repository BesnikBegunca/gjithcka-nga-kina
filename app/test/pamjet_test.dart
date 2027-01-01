// Vizaton ekranet me shkronjat dhe fotot e vërteta dhe i ruan te build/pamje.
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

void main() {
  setUpAll(() async {
    Future<void> font(String f, File p) async {
      if (p.existsSync()) await (FontLoader(f)..addFont(p.readAsBytes().then((b) => ByteData.sublistView(b)))).load();
    }

    await font('Archivo', File('assets/fonts/Archivo.ttf'));
    await font('MaterialIcons', File('${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'));
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({'miat': ['145|prove', '144|prove', '142|prove'], 'prove_hyre': true, 'k_name': 'Klient Prove', 'k_phone': '044 000 000', 'k_city': 'Prishtinë'});
    klienti = Klienti(await SharedPreferences.getInstance());
    await klienti.depo.dergoOferte(145, const [Oferta(12600, city: 'Foshan'), Oferta(13900, city: 'Guangzhou'), Oferta(11800, city: 'Foshan')], 4200, 3300);
    await klienti.rifresko();
  });

  final key = GlobalKey();
  Future<void> hap(WidgetTester t, Size s, Widget w) async {
    t.view
      ..physicalSize = s * 2
      ..devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(RepaintBoundary(key: key, child: Aplikacioni(home: w)));
    await t.pump(const Duration(milliseconds: 400));
  }

  Future<void> foto(WidgetTester t, String n) async {
    await t.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 600));
    await t.runAsync(() async {
      final img = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
      final b = await img.toByteData(format: ui.ImageByteFormat.png);
      await (await File('build/pamje/$n.png').create(recursive: true)).writeAsBytes(b!.buffer.asUint8List());
    });
    expect(t.takeException(), isNull);
  }

  testWidgets('telefoni: ballina dhe porositë', (t) async {
    await hap(t, tel, const Kreu());
    await foto(t, 'tel-1-ballina');
    await t.drag(find.byType(ListView).first, const Offset(0, -900));
    await foto(t, 'tel-2-katalogu');
    await t.tap(find.text('Porositë').last);
    await foto(t, 'tel-3-porosite');
    await t.tap(find.text('Unë').last);
    await foto(t, 'tel-8-une');
  });

  testWidgets('telefoni: kërkesa niset me të dhënat e ruajtura', (t) async {
    await hap(t, tel, const Kreu());
    await t.tap(find.byTooltip('Kërkesë e re'));
    await t.pumpAndSettle();
    await foto(t, 'tel-4-kerkesa');
    await t.tap(find.text('Dërgo kërkesën'));
    await t.pumpAndSettle();
    expect(find.text('Plotëso këtë fushë.'), findsWidgets);
    await t.enterText(find.byKey(const ValueKey('title')), 'Tavolinë druri');
    await t.tap(find.text('Dërgo kërkesën'));
    await t.pumpAndSettle();
    expect(find.text('Kërkesa u nis.'), findsOneWidget);
    await foto(t, 'tel-13-u-nis');
    await t.tap(find.text('Në rregull'));
    await t.pumpAndSettle();
    expect(klienti.miat.first.title, 'Tavolinë druri');
    expect(find.text('Tavolinë druri'), findsOneWidget);
  });

  testWidgets('telefoni: tastiera mbyllet', (t) async {
    await hap(t, tel, const Kreu());
    await t.tap(find.byTooltip('Kërkesë e re'));
    await t.pumpAndSettle();
    final dpr = t.view.devicePixelRatio;
    bool hapur() => t.testTextInput.isVisible;
    Future<void> shkruaj() async {
      await t.showKeyboard(find.byKey(const ValueKey('qty')));
      t.view.viewInsets = FakeViewPadding(bottom: 320 * dpr);
      await t.pumpAndSettle();
      expect(hapur(), isTrue);
    }

    addTearDown(t.view.resetViewInsets);
    await shkruaj();
    await foto(t, 'tel-17-tastiera');
    await t.tap(find.text('Mbylle'));
    await t.pumpAndSettle();
    expect(hapur(), isFalse);

    // Me prekje në vend bosh.
    await shkruaj();
    await t.tap(find.text('Kërkesë e re').last);
    await t.pumpAndSettle();
    expect(hapur(), isFalse);

    // Me rrëshqitje.
    await shkruaj();
    await t.drag(find.byType(SingleChildScrollView).last, const Offset(0, -60));
    await t.pumpAndSettle();
    expect(hapur(), isFalse);
    t.view.resetViewInsets();
    await t.pumpAndSettle();
    expect(find.text('Mbylle'), findsNothing);
  });

  testWidgets('telefoni: WhatsApp hapet me numrin e tyre', (t) async {
    final hapur = <String>[];
    const k = MethodChannel('plugins.flutter.io/url_launcher');
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(k, (c) async {
      hapur.add((c.arguments as Map)['url'] as String);
      return true;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(k, null));
    await hap(t, tel, const Kreu());
    await t.tap(find.text('WhatsApp'));
    await t.pumpAndSettle();
    expect(hapur.single, startsWith('whatsapp://send?phone=38346998000&text='));
  });

  testWidgets('telefoni: oferta pranohet', (t) async {
    await hap(t, tel, const Porosia(145));
    await foto(t, 'tel-5-oferta');
    await t.drag(find.byType(ListView).first, const Offset(0, -900));
    await foto(t, 'tel-6-totali');
    expect(find.text('193 €'), findsOneWidget);
    await t.tap(find.text('Prano ofertën'));
    await t.pumpAndSettle();
    expect(klienti.miat.firstWhere((k) => k.nr == 145).status, 'accepted');
  });

  testWidgets('telefoni: gjurmimi me kod', (t) async {
    await hap(t, tel, const Kreu());
    await t.tap(find.text('Porositë').last);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).last, 'gk 7kp2 a139');
    await foto(t, 'tel-14-kodi');
    await t.tap(find.byTooltip('Gjeje porosinë'));
    await t.pump();
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 90));
    }
    await foto(t, 'tel-15-skanimi');
    for (var i = 0; i < 14 && find.text('U gjet').evaluate().isEmpty; i++) {
      await t.pump(const Duration(milliseconds: 150));
    }
    await foto(t, 'tel-16-u-gjet');
    await t.pumpAndSettle();
    await foto(t, 'tel-12-gjurmimi');
    expect(find.text('Solarium horizontal'), findsOneWidget);
    expect(find.textContaining('€'), findsNothing);
  });

  testWidgets('telefoni: ndjekja', (t) async {
    await hap(t, tel, const Porosia(142));
    await foto(t, 'tel-7-ndjekja');
  });

  testWidgets('kompjuteri: hyrja dhe paneli', (t) async {
    await hap(t, mac, const Ekipi());
    await t.pumpAndSettle();
    await t.tap(find.textContaining('Nr. 147'));
    await t.pumpAndSettle();
    await foto(t, 'mac-1-kerkesat');
    await t.drag(find.descendant(of: find.byType(Detajet), matching: find.byType(ListView)), const Offset(0, -420));
    await t.pumpAndSettle();
    final fushat = find.descendant(of: find.byType(Detajet), matching: find.byType(TextField));
    for (final (i, x) in ['Do të thirret nesër', 'Fabrika 1', 'Foshan', '118', '42', '33'].indexed) {
      await t.enterText(fushat.at(i), x);
    }
    await t.pumpAndSettle();
    await t.drag(find.descendant(of: find.byType(Detajet), matching: find.byType(ListView)), const Offset(0, -700));
    await t.pumpAndSettle();
    expect(find.text('193 €'), findsOneWidget);
    await foto(t, 'mac-2-oferta');
    await t.tap(find.text('Dërgo ofertën'));
    await t.pumpAndSettle();
    expect((await klienti.depo.lista()).firstWhere((k) => k.nr == 147).status, 'offered');
    await t.tap(find.text('Dërgesat'));
    await t.pumpAndSettle();
    await t.tap(find.textContaining('Nr. 142'));
    await t.pumpAndSettle();
    await foto(t, 'mac-3-dergesat');
  });

  testWidgets('kompjuteri: menaxhimi', (t) async {
    await hap(t, mac, const Ekipi());
    await t.pumpAndSettle();
    await t.tap(find.text('Produktet'));
    await t.pumpAndSettle();
    await foto(t, 'mac-4-produktet');
    await t.tap(find.text('Projektor'));
    await t.pumpAndSettle();
    await foto(t, 'mac-5-produkti');
    await t.enterText(find.byType(TextField).at(1), '89,50');
    await t.tap(find.text('Ruaj'));
    await t.pumpAndSettle();
    expect(find.text('89,50 €'), findsOneWidget);
    expect(klienti.dyqani.produktet.last.cmimi, 8950);
    await t.tap(find.text('Klientët'));
    await t.pumpAndSettle();
    await foto(t, 'mac-6-klientet');
    await t.tap(find.textContaining('iPhone 15 Pro'));
    await t.pumpAndSettle();
    await foto(t, 'mac-11-klienti');
    await t.tap(find.textContaining('A142'));
    await t.pumpAndSettle();
    expect(find.byType(Detajet), findsOneWidget);
    expect(find.text('GK-7KP2-A142'), findsOneWidget);
    await t.tap(find.text('Cilësimet'));
    await t.pumpAndSettle();
    await foto(t, 'mac-7-cilesimet');
  });

  testWidgets('kompjuteri: ekipi shton kërkesë dhe e shënon të pranuar', (t) async {
    await hap(t, mac, const Ekipi());
    await t.pumpAndSettle();
    await t.tap(find.text('Kërkesë e re'));
    await t.pumpAndSettle();
    await foto(t, 'mac-8-kerkese-e-re');
    await t.enterText(find.byKey(const ValueKey('title')), 'Rafte metalike');
    await t.tap(find.text('Ruaje kërkesën'));
    await t.pumpAndSettle();
    expect(find.text('Shkruaj numrin e telefonit.', skipOffstage: false), findsOneWidget);
    for (final (k, x) in [('name', 'Klient DM'), ('phone', '044111222'), ('city', 'Pejë')]) {
      await t.ensureVisible(find.byKey(ValueKey(k), skipOffstage: false));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(ValueKey(k)), x);
    }
    await t.tap(find.text('Ruaje kërkesën'));
    await t.pumpAndSettle();
    expect(find.text('Rafte metalike'), findsWidgets);
    await t.tap(find.textContaining('Nr. 145'));
    await t.pumpAndSettle();
    await t.drag(find.descendant(of: find.byType(Detajet), matching: find.byType(ListView)), const Offset(0, -1200));
    await t.pumpAndSettle();
    await t.tap(find.text('C, 193 €'));
    await t.pumpAndSettle();
    await t.tap(find.text('Po, u pranua'));
    await t.pumpAndSettle();
    expect((await klienti.depo.lista()).firstWhere((k) => k.nr == 145).chosen, 2);
  });

  testWidgets('kompjuteri: data e arritjes', (t) async {
    await hap(t, mac, const Ekipi());
    await t.pumpAndSettle();
    await t.tap(find.text('Dërgesat'));
    await t.pumpAndSettle();
    await t.tap(find.textContaining('Nr. 142'));
    await t.pumpAndSettle();
    final data = find.textContaining('Pritet rreth', skipOffstage: false);
    await t.scrollUntilVisible(data, 200, scrollable: find.descendant(of: find.byType(Detajet), matching: find.byType(Scrollable)).first);
    await t.pumpAndSettle();
    await t.tap(data);
    await t.pumpAndSettle();
    await foto(t, 'mac-9-data');
    await t.tap(find.byType(TextButton).last);
    await t.pumpAndSettle();
    await foto(t, 'mac-10-dergesa');
  });

  testWidgets('kompjuteri: fatura, vula dhe nënshkrimi', (t) async {
    await klienti.depo.gjendja(142, 'delivered');
    await hap(t, mac, const Ekipi());
    await t.pumpAndSettle();
    await t.tap(find.text('Arkivi'));
    await t.pumpAndSettle();
    await t.tap(find.textContaining('Nr. 142'));
    await t.pumpAndSettle();
    final b = find.text('Bëje faturën', skipOffstage: false);
    await t.scrollUntilVisible(b, 200, scrollable: find.descendant(of: find.byType(Detajet), matching: find.byType(Scrollable)).first);
    await t.pumpAndSettle();
    await foto(t, 'mac-12-beje-faturen');
    await t.tap(b);
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await t.pumpAndSettle();
    await foto(t, 'mac-13-fatura');
    await t.tap(find.text('Nënshkruan marrësi'));
    await t.pumpAndSettle();
    await t.tap(find.text('Nënshkruaj dhe vulose'));
    await t.pumpAndSettle();
    expect(find.textContaining('duhet të nënshkruajë'), findsOneWidget);
    final r = t.getRect(find.byKey(const ValueKey('nenshkrimi')));
    final g = await t.startGesture(r.centerLeft + const Offset(90, 20));
    for (var i = 1; i < 40; i++) {
      await g.moveTo(r.centerLeft + Offset(90 + i * 9, 20 - 50 * (i % 8 - 4) / 4));
    }
    await g.up();
    await t.pumpAndSettle();
    await foto(t, 'mac-14-nenshkrimi');
    await t.tap(find.text('Nënshkruaj dhe vulose'));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await t.pumpAndSettle();
    expect((await klienti.depo.faturat()).single.nenshkruar, isTrue);
    expect(find.text('Nënshkruan marrësi'), findsNothing);
    await foto(t, 'mac-15-e-nenshkruar');
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    await t.tap(find.text('Faturat'));
    await t.pumpAndSettle();
    await foto(t, 'mac-16-faturat');
    expect(find.textContaining('-0001'), findsWidgets);
  });

  Future<void> firmos(WidgetTester t) async {
    final r = t.getRect(find.byKey(const ValueKey('nenshkrimi')));
    final g = await t.startGesture(r.centerLeft + Offset(r.width * .15, 10));
    for (var i = 1; i < 40; i++) {
      await g.moveTo(r.centerLeft + Offset(r.width * (.15 + i * .017), 10 - r.height * .2 * (i % 8 - 4) / 4));
    }
    await g.up();
    await t.pumpAndSettle();
  }

  Future<void> prekPrit(WidgetTester t, Finder f) async {
    await t.tap(f);
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await t.pumpAndSettle();
  }

  testWidgets('telefoni: klienti e nënshkruan vetë faturën', (t) async {
    await klienti.depo.gjendja(142, 'delivered');
    await klienti.depo.beFature(142);
    await klienti.rifresko();
    await hap(t, tel, const Porosia(142));
    await t.pumpAndSettle();
    final f = find.text('Prek dhe nënshkruaje', skipOffstage: false);
    await t.scrollUntilVisible(f, 300, scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    await foto(t, 'tel-18-karta-e-fatures');
    await prekPrit(t, f);
    await foto(t, 'tel-19-fatura');
    await t.tap(find.text('Nënshkruaje faturën'));
    await t.pumpAndSettle();
    await firmos(t);
    await foto(t, 'tel-20-nenshkrimi');
    await prekPrit(t, find.text('Nënshkruaj dhe vulose'));
    await foto(t, 'tel-21-e-nenshkruar');
    expect(find.text('Nënshkruaje faturën'), findsNothing);
    expect(find.text('Printo'), findsOneWidget);
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    expect(find.text('E vulosur dhe e nënshkruar'), findsOneWidget);
  });

  testWidgets('kompjuteri: nënshkrimi nga menyja Faturat', (t) async {
    await klienti.depo.gjendja(142, 'delivered');
    await klienti.depo.beFature(142);
    await hap(t, mac, const Ekipi());
    await t.pumpAndSettle();
    await t.tap(find.text('Faturat'));
    await t.pumpAndSettle();
    await prekPrit(t, find.text('Pret nënshkrimin'));
    await foto(t, 'mac-17-fatura-nga-lista');
    await t.tap(find.text('Nënshkruan marrësi'));
    await t.pumpAndSettle();
    await firmos(t);
    await prekPrit(t, find.text('Nënshkruaj dhe vulose'));
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    expect(find.text('E nënshkruar'), findsOneWidget);
  });

  testWidgets('kompjuteri: ekrani i hyrjes', (t) async {
    await klienti.depo.dil();
    await hap(t, mac, const Ekipi());
    await foto(t, 'mac-0-hyrja');
  });

  testWidgets('paneli në telefon', (t) async {
    await hap(t, tel, const Ekipi());
    await t.pumpAndSettle();
    await foto(t, 'tel-9-paneli');
    await t.tap(find.textContaining('Nr. 146'));
    await t.pumpAndSettle();
    await foto(t, 'tel-10-paneli-detajet');
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('Produktet'), 120, scrollable: find.byType(Scrollable).last);
    await t.pumpAndSettle();
    await t.tap(find.text('Produktet'));
    await t.pumpAndSettle();
    await foto(t, 'tel-11-paneli-produktet');
  });

  testWidgets('shkronjat e mëdha nuk e prishin ekranin', (t) async {
    t.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    for (final w in <Widget>[const Kreu(), const KerkesaRe(), const Porosia(142), const Porosia(145)]) {
      await hap(t, const Size(360, 700), w);
      await t.pump(const Duration(seconds: 1));
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    }
  });
}
