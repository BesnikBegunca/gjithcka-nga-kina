import 'dart:math';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// S'ka llogari: klienti është telefoni. Numri krijohet një herë dhe rri vetëm në këtë pajisje;
/// serveri e ruan të koduar, që porositë e të njëjtit telefon të rrinë bashkë.
String pajisjaId(SharedPreferences p) {
  final s = p.getString('pajisja_id');
  if (s != null) return s;
  final r = Random.secure(), n = [for (var i = 0; i < 16; i++) r.nextInt(256).toRadixString(16).padLeft(2, '0')].join();
  p.setString('pajisja_id', n);
  return n;
}

/// "iPhone 15 Pro, iOS 26.1" ose "Samsung SM-S918B, Android 16".
/// Vetëm informatë për ekipin: kur nuk lexohet, kërkesa dërgohet njësoj.
Future<String> pajisjaEmri() => _lexo().timeout(const Duration(seconds: 2), onTimeout: () => '');

Future<String> _lexo() async {
  try {
    final d = DeviceInfoPlugin();
    switch (defaultTargetPlatform) {
      case TargetPlatform.iOS:
        final i = await d.iosInfo;
        return '${i.modelName}, iOS ${i.systemVersion}';
      case TargetPlatform.android:
        final a = await d.androidInfo;
        final m = a.manufacturer.isEmpty ? '' : a.manufacturer[0].toUpperCase() + a.manufacturer.substring(1);
        return '${a.model.toLowerCase().startsWith(m.toLowerCase()) ? a.model : '$m ${a.model}'}, Android ${a.version.release}';
      default:
        return 'Kompjuter';
    }
  } on MissingPluginException {
    return '';
  } on PlatformException {
    return '';
  }
}
