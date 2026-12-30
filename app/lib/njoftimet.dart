import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'store.dart';

/// Ura me iPhone-in (tool/iphone) dhe Android-in (tool/android): njoftimet, widget-i dhe karta e porosisë.
/// Në kompjuter dhe në teste thjesht hesht.
class Njoftimet {
  Njoftimet._();
  static final i = Njoftimet._();
  static const _k = MethodChannel('gjithcka/njoftimet');

  /// "papyetur", "lejuar", "ndaluar", ose null kur këtu s'ka njoftime.
  final gjendja = ValueNotifier<String?>(null);
  void Function(String lloji, int nr)? kurPrekje;
  String _dergimi = '';
  Timer? _pret;

  static Future<T?> _thirr<T>(String m, [Object? a]) async {
    try {
      return await _k.invokeMethod<T>(m, a);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<void> nis() async {
    _k.setMethodCallHandler((c) async {
      if (c.method == 'token') await sinkronizo();
      if (c.method == 'prekje') await prekja();
      if (c.method == 'erdhi') await klienti.rifresko();
    });
    // Disa ndryshime njëri pas tjetrit bëhen një dërgim i vetëm.
    klienti.addListener(() {
      _pret?.cancel();
      _pret = Timer(const Duration(milliseconds: 400), sinkronizo);
    });
    await kontrollo();
    await sinkronizo();
  }

  Future<void> kontrollo() async => gjendja.value = await _thirr<String>('gjendja');

  Future<void> lejo() async {
    gjendja.value = await _thirr<String>('lejo');
    await sinkronizo();
  }

  Future<void> cilesimet() => _thirr<void>('cilesimet');

  Future<void> prekja() async {
    final d = await _thirr<Map<Object?, Object?>>('prekja');
    if (d == null) return;
    await klienti.rifresko();
    kurPrekje?.call('${d['lloji']}', d['nr'] as int? ?? 0);
  }

  /// Porosia që shihet te widget-i: ajo në rrugë që ka lëvizur e fundit.
  static Kerkesa? kryesorja(List<Kerkesa> l) {
    final r = l.where((k) => k.neRruge).toList()..sort((a, b) => (b.dates[b.status] ?? '').compareTo(a.dates[a.status] ?? ''));
    return r.firstOrNull;
  }

  Future<void> sinkronizo() async {
    // Pa internet lista mund të jetë e paplotë; mos i hiq kartat për këtë.
    if (gjendja.value == null || klienti.gabim != null) return;
    final celesat = [for (final (nr, c) in klienti.celesat) {'nr': nr, 'celesi': c}];
    await _thirr<void>('kerkesat', celesat);
    final k = kryesorja(klienti.miat);
    final mbaruar = k == null ? klienti.miat.where((x) => x.nr == klienti.prefs.getInt('karta') && x.status == 'delivered').firstOrNull : null;
    final p = k ?? mbaruar;
    await _thirr<void>(
        'porosia', p == null ? null : jsonEncode({'nr': p.nr, 'celesi': klienti.celesi(p.nr), 'titulli': p.title, 'hapi': hapat.indexOf(p.status), 'arrin': p.arrin}));
    if (k != null) await klienti.prefs.setInt('karta', k.nr);

    if (klienti.depo.prove) return;
    if (defaultTargetPlatform == TargetPlatform.android) {
      final aktive = klienti.miat.where((x) => x.status != 'delivered' && x.status != 'cancelled');
      final e = klienti.prefs.getString('ekipi') ?? '';
      await _thirr<void>(
          'ndiq',
          jsonEncode({
            'serveri': api,
            'kerkesat': [for (final x in aktive) {'nr': x.nr, 'celesi': klienti.celesi(x.nr), 'status': x.status}],
            'karta': k?.nr ?? 0,
            'ekipi': e,
            'fundit': klienti.prefs.getInt('ekipi_fundit') ?? 0,
          }));
      return;
    }
    if (gjendja.value != 'lejuar') return;
    final t = await _thirr<Map<Object?, Object?>>('token');
    final token = '${t?['token'] ?? ''}';
    if (token.isEmpty) return;
    final trupi = {'token': token, 'fillimi': '${t?['fillimi'] ?? ''}', 'kerkesat': celesat};
    final shenja = '${jsonEncode(trupi)}${klienti.prefs.getString('ekipi')}';
    if (shenja == _dergimi) return;
    try {
      await klienti.depo.pajisja(trupi);
      _dergimi = shenja;
    } on Gabim {
      return; // Provohet prapë te rifreskimi i ardhshëm.
    }
  }
}
