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
        builder: (_, child) => Tastiera(child: child!),
        // Në Mac dhe Windows hapet paneli i ekipit, në telefon ana e klientit.
        home: home ?? (desktop ? const Ekipi() : const Kreu()),
      );
}

/// Tastiera mbyllet kudo: me prekje jashtë fushës ose me butonin "Mbylle" mbi të.
/// Tastiera e numrave në iPhone nuk ka vetë asnjë buton për t'u mbyllur.
class Tastiera extends StatelessWidget {
  const Tastiera({super.key, required this.child});
  final Widget child;
  static const _h = 48.0;

  static void mbylle() => FocusManager.instance.primaryFocus?.unfocus();

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context), b = mq.viewInsets.bottom;
    // Nën 80 pikë s'është tastierë, por vetëm shiriti i sistemit.
    final hapur = b > 80;
    return Stack(children: [
      Positioned.fill(
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          excludeFromSemantics: true,
          onTap: mbylle,
          child: MediaQuery(data: hapur ? mq.copyWith(viewInsets: mq.viewInsets.copyWith(bottom: b + _h)) : mq, child: child),
        ),
      ),
      if (hapur)
        Positioned(
          left: 0, right: 0, bottom: b, height: _h, //
          child: Material(
            color: ink,
            child: Align(
              alignment: Alignment.centerRight,
              child: InkWell(
                onTap: mbylle,
                child: SizedBox(
                  height: _h,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text('Mbylle', textScaler: TextScaler.noScaling, style: ts(17, w: 750, c: Colors.white)),
                      const SizedBox(width: 8),
                      const Icon(Icons.keyboard_hide_outlined, size: 24, color: lime),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
    ]);
  }
}
