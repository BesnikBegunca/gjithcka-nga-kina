import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'klienti.dart';
import 'njoftimet.dart';
import 'paneli.dart';
import 'store.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  klienti = Klienti(await SharedPreferences.getInstance());
  runApp(const Aplikacioni());
  if (desktop) return;
  Njoftimet.i.kurPrekje = (lloji, nr) => navigatori.currentState?.push(MaterialPageRoute<void>(builder: (_) => lloji == 'ekipi' ? const Ekipi() : Porosia(nr)));
  await klienti.rifresko();
  await Njoftimet.i.nis();
  await Njoftimet.i.prekja(); // Aplikacioni u hap duke prekur një njoftim.
}

final navigatori = GlobalKey<NavigatorState>();

class Aplikacioni extends StatelessWidget {
  const Aplikacioni({super.key, this.home});
  final Widget? home;
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Gjithçka nga Kina',
        navigatorKey: home == null ? navigatori : null,
        locale: const Locale('sq'),
        supportedLocales: const [Locale('sq')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        debugShowCheckedModeBanner: false,
        theme: tema(),
        // Në Mac dhe Windows hapet paneli i ekipit, në telefon ana e klientit.
        home: home ?? (desktop ? const Ekipi() : const Kreu()),
      );
}
