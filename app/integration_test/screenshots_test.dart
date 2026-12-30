// Hapet në iPhone (simulator) dhe fotografon ekranet e vërteta.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gjithcka/klienti.dart';
import 'package:gjithcka/main.dart';
import 'package:gjithcka/store.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final b = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('ekranet', (t) async {
    SharedPreferences.setMockInitialValues({'miat': ['147|prove', '142|prove']});
    klienti = Klienti(await SharedPreferences.getInstance());
    await klienti.depo.dergoOferte(147, const [Oferta(12600, city: 'Foshan'), Oferta(13900, city: 'Guangzhou'), Oferta(11800, city: 'Foshan')], 4200, 3300);
    Future<void> shot(String n) async {
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 250));
      }
      await b.takeScreenshot(n);
    }

    for (final (n, w) in <(String, Widget)>[('1-ballina', const Kreu()), ('2-kerkesa', const KerkesaRe()), ('3-oferta', const Porosia(147)), ('4-ndjekja', const Porosia(142))]) {
      await t.pumpWidget(Aplikacioni(key: UniqueKey(), home: w));
      await klienti.rifresko();
      await shot(n);
    }
  });
}
