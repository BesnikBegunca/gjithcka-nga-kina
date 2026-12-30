import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Adresa e serverit: --dart-define=API=https://…
/// Pa të, aplikacioni punon me të dhëna prove që ruhen vetëm në pajisje.
const api = String.fromEnvironment('API');
const telefoni = '+38346998000';
const instagram = 'https://www.instagram.com/gjithckangakina/';

const rrjedha = ['new', 'searching', 'offered', 'accepted', 'paid', 'depot', 'transit', 'customs', 'delivered'];

/// Hapat që i sheh klienti te ndjekja.
const hapat = ['paid', 'depot', 'transit', 'customs', 'delivered'];

String emri(String s) =>
    const {
      'new': 'E re',
      'searching': 'Duke kërkuar',
      'offered': 'Oferta u dërgua',
      'accepted': 'U pranua',
      'paid': 'Porosia u pagua',
      'depot': 'Te depoja në Kinë',
      'transit': 'Në rrugë',
      'customs': 'Dogana',
      'delivered': 'Te ti në Kosovë',
      'cancelled': 'E anuluar',
    }[s] ??
    s;

/// 290000 → "2.900 €", 11850 → "118,50 €"
String euro(int cent) {
  final e = (cent ~/ 100).toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]}.');
  return cent % 100 == 0 ? '$e €' : '$e,${(cent % 100).toString().padLeft(2, '0')} €';
}

/// "1.200", "118,50" ose "118.5" → cent; null kur nuk është shumë.
int? cent(String s) {
  var t = s.replaceAll(RegExp(r'[€\s]'), '');
  if (t.contains(',')) {
    t = t.replaceAll('.', '').replaceFirst(',', '.');
  } else if (RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(t)) {
    t = t.replaceAll('.', '');
  }
  if (!RegExp(r'^\d{1,8}(\.\d{1,2})?$').hasMatch(t)) return null;
  return (double.parse(t) * 100).round();
}

const _muajt = ['janar', 'shkurt', 'mars', 'prill', 'maj', 'qershor', 'korrik', 'gusht', 'shtator', 'tetor', 'nëntor', 'dhjetor'];
String dita(String? iso) {
  final d = iso == null ? null : DateTime.tryParse(iso)?.toLocal();
  return d == null ? '' : '${d.day} ${_muajt[d.month - 1]}';
}

class Artikull {
  const Artikull(this.id, this.emri, this.foto, this.cmimi, {this.shenim = ''});
  final String id, emri, foto, shenim;
  final int? cmimi;
}

const katalogu = [
  Artikull('dent', 'Set dentar R4', 'assets/foto/dent.jpg', 290000, shenim: 'Vjen i zhdoganuar'),
  Artikull('solh', 'Solarium horizontal', 'assets/foto/solh.jpg', 430000, shenim: 'Me doganë të paguar'),
  Artikull('solv', 'Solarium vertikal', 'assets/foto/solv.jpg', 640000, shenim: 'Me doganë të paguar'),
  Artikull('tread', 'Shirit për ecje', 'assets/foto/tread.jpg', null),
  Artikull('proj', 'Projektor', 'assets/foto/proj.jpg', null),
];

class Oferta {
  const Oferta(this.price, {this.city = '', this.supplier = ''});
  Oferta.fromJson(Map<String, dynamic> j) : this(j['price'] as int, city: j['city'] as String? ?? '', supplier: j['supplier'] as String? ?? '');
  final int price;
  final String city, supplier;
  Map<String, dynamic> toJson() => {'price': price, 'city': city, 'supplier': supplier};
}

class Kerkesa {
  Kerkesa.fromJson(Map<String, dynamic> j)
      : nr = j['nr'] as int,
        status = j['status'] as String,
        title = j['title'] as String,
        qty = j['qty'] as int,
        biz = j['biz'] == true,
        container = j['container'] == true,
        link = j['link'] as String? ?? '',
        note = j['note'] as String? ?? '',
        name = j['name'] as String? ?? '',
        phone = j['phone'] as String? ?? '',
        city = j['city'] as String? ?? '',
        photo = _url(j['photo'] as String?) ?? katalogu.where((a) => a.id == j['catalog']).firstOrNull?.foto,
        depotPhoto = _url(j['depot_photo'] as String?),
        offers = [for (final o in j['offers'] as List? ?? []) Oferta.fromJson(Map<String, dynamic>.from(o as Map))],
        transport = j['transport'] as int? ?? 0,
        customs = j['customs'] as int? ?? 0,
        chosen = j['chosen'] as int?,
        dates = Map<String, String>.from(j['dates'] as Map? ?? {});

  static String? _url(String? p) => p != null && p.startsWith('/') ? '$api$p' : p;

  final int nr, qty, transport, customs;
  final String status, title, link, note, name, phone, city;
  final bool biz, container;
  final String? photo, depotPhoto;
  final List<Oferta> offers;
  final int? chosen;
  final Map<String, String> dates;

  int get meELira {
    var b = 0;
    for (var i = 1; i < offers.length; i++) {
      if (offers[i].price < offers[b].price) b = i;
    }
    return b;
  }

  int total([int? i]) => offers.isEmpty ? 0 : offers[i ?? chosen ?? meELira].price + transport + customs;
  bool get neRruge => const ['paid', 'depot', 'transit', 'customs'].contains(status);
  String get sasia => qty == 1 ? '1 copë' : '$qty copë';
}

class Gabim implements Exception {
  Gabim(this.msg, [this.kodi = 0]);
  final String msg;
  final int kodi;
  @override
  String toString() => msg;
}

/// Krejt veprimet që i duhen aplikacionit. Dy versione: serveri i vërtetë dhe prova në pajisje.
abstract class Depo {
  bool get prove;
  bool get hyre;
  Future<Map<String, dynamic>> krijo(Map<String, dynamic> k, Uint8List? foto);
  Future<Kerkesa> shiko(int nr, String token);
  Future<Kerkesa> prano(int nr, String token, int i);
  Future<void> fshi(int nr, String token);
  Future<void> hyr(String fjalekalimi);
  Future<void> dil();
  Future<List<Kerkesa>> lista();
  Future<Kerkesa> dergoOferte(int nr, List<Oferta> offers, int transport, int customs);
  Future<Kerkesa> gjendja(int nr, String status, {Uint8List? foto});
}

class ServerDepo implements Depo {
  ServerDepo(this.prefs);
  final SharedPreferences prefs;
  final _c = http.Client();

  @override
  bool get prove => false;
  @override
  bool get hyre => prefs.getString('ekipi') != null;

  Future<dynamic> _send(String m, String path, {Object? body, String? token, bool ekipi = false}) async {
    final r = http.Request(m, Uri.parse('$api$path'));
    if (body != null) {
      r.headers['Content-Type'] = 'application/json';
      r.body = jsonEncode(body);
    }
    if (token != null) r.headers['X-Token'] = token;
    if (ekipi) r.headers['Authorization'] = 'Bearer ${prefs.getString('ekipi') ?? ''}';
    final http.Response a;
    try {
      a = await http.Response.fromStream(await _c.send(r).timeout(const Duration(seconds: 40)));
    } on Exception {
      throw Gabim('Nuk ka lidhje. Kontrollo internetin dhe provo përsëri.');
    }
    dynamic d;
    try {
      d = jsonDecode(utf8.decode(a.bodyBytes));
    } on FormatException {
      d = null;
    }
    if (a.statusCode >= 400) {
      if (a.statusCode == 401 && ekipi) await prefs.remove('ekipi');
      final t = d is Map ? d['detail'] : null;
      throw Gabim(t is String ? t : 'Diçka shkoi keq. Provo përsëri.', a.statusCode);
    }
    return d;
  }

  Kerkesa _k(dynamic d) => Kerkesa.fromJson(d as Map<String, dynamic>);
  String? _b(Uint8List? f) => f == null ? null : base64Encode(f);

  @override
  Future<Map<String, dynamic>> krijo(Map<String, dynamic> k, Uint8List? foto) async =>
      await _send('POST', '/kerkesat', body: {...k, 'photo': _b(foto)}) as Map<String, dynamic>;
  @override
  Future<Kerkesa> shiko(int nr, String token) async => _k(await _send('GET', '/kerkesat/$nr', token: token));
  @override
  Future<Kerkesa> prano(int nr, String token, int i) async => _k(await _send('POST', '/kerkesat/$nr/prano', token: token, body: {'i': i}));
  @override
  Future<void> fshi(int nr, String token) => _send('DELETE', '/kerkesat/$nr', token: token);
  @override
  Future<void> hyr(String f) async =>
      prefs.setString('ekipi', (await _send('POST', '/ekipi/hyrja', body: {'password': f}) as Map)['token'] as String);
  @override
  Future<void> dil() => prefs.remove('ekipi');
  @override
  Future<List<Kerkesa>> lista() async => [for (final d in await _send('GET', '/ekipi/kerkesat', ekipi: true) as List) _k(d)];
  @override
  Future<Kerkesa> dergoOferte(int nr, List<Oferta> o, int t, int c) async =>
      _k(await _send('PUT', '/ekipi/kerkesat/$nr/oferta', ekipi: true, body: {'offers': [for (final x in o) x.toJson()], 'transport': t, 'customs': c}));
  @override
  Future<Kerkesa> gjendja(int nr, String s, {Uint8List? foto}) async =>
      _k(await _send('PATCH', '/ekipi/kerkesat/$nr', ekipi: true, body: {'status': s, 'depot_photo': _b(foto)}));
}

/// Të njëjtat rregulla si serveri, por gjithçka rri në këtë pajisje.
class ProveDepo implements Depo {
  ProveDepo(this.prefs) {
    final s = prefs.getString('prove');
    _all = s == null ? _shembujt() : [for (final m in jsonDecode(s) as List) Map<String, dynamic>.from(m as Map)];
  }
  final SharedPreferences prefs;
  late final List<Map<String, dynamic>> _all;

  @override
  bool get prove => true;
  @override
  bool get hyre => prefs.getBool('prove_hyre') ?? false;

  static String _para(int dite) => DateTime.now().subtract(Duration(days: dite)).toIso8601String();

  static List<Map<String, dynamic>> _shembujt() {
    Map<String, dynamic> k(int nr, String t, int q, String st, String? foto, int d, {bool kont = false, List<Oferta> of = const [], int tr = 0, int dg = 0, int? z}) {
      final i = rrjedha.indexOf(st);
      return {
        'nr': nr, 'status': st, 'title': t, 'qty': q, 'biz': q > 1 || kont, 'container': kont, 'link': '', 'note': '',
        'name': 'Klient prove', 'phone': '044 000 000', 'city': 'Prishtinë', 'photo': foto, 'depot_photo': i >= 5 ? 'assets/foto/kutia.png' : null,
        'offers': [for (final o in of) o.toJson()], 'transport': tr, 'customs': dg, 'chosen': z,
        'dates': {for (var s = 0; s <= i; s++) if (s != 1 || i == 1) rrjedha[s]: _para((d - s * 3).clamp(0, 99))}, 'token': 'prove', //
      };
    }

    return [
      k(147, 'Kolltuk bouclé, i kaltër', 1, 'new', 'assets/foto/kolltuk.png', 0),
      k(146, 'Projektor', 20, 'searching', 'assets/foto/proj.jpg', 1),
      k(145, 'Set dentar R4', 1, 'offered', 'assets/foto/dent.jpg', 6, of: const [Oferta(290000, city: 'Foshan')]),
      k(144, 'Shirit për ecje', 2, 'accepted', 'assets/foto/tread.jpg', 9,
          of: const [Oferta(31000, city: 'Ningbo'), Oferta(28400, city: 'Yiwu')], tr: 9600, dg: 7100, z: 1),
      k(142, 'Kolltuk bouclé, i kaltër', 1, 'transit', 'assets/foto/kolltuk.png', 20,
          of: const [Oferta(12600, city: 'Foshan'), Oferta(13900, city: 'Guangzhou'), Oferta(11800, city: 'Foshan')], tr: 4200, dg: 3300, z: 2),
      k(139, 'Solarium horizontal', 3, 'customs', 'assets/foto/solh.jpg', 26, kont: true, of: const [Oferta(1290000, city: 'Guangzhou')], z: 0),
    ];
  }

  Future<void> _ruaj() => prefs.setString('prove', jsonEncode(_all));
  Map<String, dynamic> _m(int nr) => _all.firstWhere((m) => m['nr'] == nr, orElse: () => throw Gabim('Kërkesa nuk u gjet.', 404));
  String? _d(Uint8List? f) => f == null ? null : 'data:image/jpeg;base64,${base64Encode(f)}';
  Kerkesa _vendos(Map<String, dynamic> m, String st) {
    if (m['status'] != st || st == 'offered') (m['dates'] as Map)[st] = DateTime.now().toIso8601String();
    m['status'] = st;
    unawaited(_ruaj());
    return Kerkesa.fromJson(m);
  }

  @override
  Future<Map<String, dynamic>> krijo(Map<String, dynamic> k, Uint8List? foto) async {
    final nr = _all.fold(147, (a, m) => (m['nr'] as int) > a ? m['nr'] as int : a) + 1;
    final art = katalogu.where((a) => a.id == k['catalog']).firstOrNull;
    final m = <String, dynamic>{
      ...k, 'nr': nr, 'token': 'prove', 'status': 'new', 'photo': _d(foto) ?? art?.foto, 'depot_photo': null, 'offers': <dynamic>[], //
      'transport': 0, 'customs': 0, 'chosen': null, 'dates': <String, String>{'new': DateTime.now().toIso8601String()},
    };
    _all.insert(0, m);
    await _ruaj();
    return m;
  }

  @override
  Future<Kerkesa> shiko(int nr, String token) async => Kerkesa.fromJson(_m(nr));
  @override
  Future<Kerkesa> prano(int nr, String token, int i) async {
    final m = _m(nr);
    if (m['status'] != 'offered') throw Gabim('Kjo ofertë nuk pranohet më.');
    m['chosen'] = i;
    return _vendos(m, 'accepted');
  }

  @override
  Future<void> fshi(int nr, String token) async {
    if (Kerkesa.fromJson(_m(nr)).neRruge) throw Gabim('Porosia është në rrugë. Na telefono për ta ndryshuar.');
    _all.removeWhere((m) => m['nr'] == nr);
    await _ruaj();
  }

  @override
  Future<void> hyr(String f) => prefs.setBool('prove_hyre', true);
  @override
  Future<void> dil() => prefs.remove('prove_hyre');
  @override
  Future<List<Kerkesa>> lista() async => [for (final m in _all) Kerkesa.fromJson(m)];
  @override
  Future<Kerkesa> dergoOferte(int nr, List<Oferta> o, int t, int c) async {
    final m = _m(nr);
    if (!const ['new', 'searching', 'offered'].contains(m['status'])) throw Gabim('Oferta është pranuar dhe nuk ndryshohet më.');
    m['offers'] = [for (final x in o) x.toJson()];
    m['transport'] = t;
    m['customs'] = c;
    return _vendos(m, 'offered');
  }

  @override
  Future<Kerkesa> gjendja(int nr, String s, {Uint8List? foto}) async {
    final m = _m(nr), i = rrjedha.indexOf(s);
    if (i > 3 && rrjedha.indexOf(m['status'] as String) < 3) throw Gabim("Klienti ende s'e ka pranuar ofertën.");
    if (i > 3) (m['dates'] as Map).removeWhere((k, _) => rrjedha.indexOf(k as String) > i);
    if (foto != null) m['depot_photo'] = _d(foto);
    return _vendos(m, s);
  }
}

/// Gjendja e aplikacionit për klientin: kërkesat e veta dhe të dhënat që mos t'i shkruajë dy herë.
class Klienti extends ChangeNotifier {
  Klienti(this.prefs) : depo = api.isEmpty ? ProveDepo(prefs) : ServerDepo(prefs);
  final SharedPreferences prefs;
  final Depo depo;
  List<Kerkesa> miat = [];
  Object? gabim;

  List<(int, String)> get _ids => [
        for (final s in prefs.getStringList('miat') ?? <String>[])
          if (s.split('|') case [final a, final b]) (int.parse(a), b),
      ];
  String _token(int nr) => _ids.firstWhere((x) => x.$1 == nr, orElse: () => (nr, '')).$2;
  Future<void> _ruaj(List<(int, String)> l) => prefs.setStringList('miat', [for (final x in l) '${x.$1}|${x.$2}']);

  int get presin => miat.where((k) => k.status == 'offered').length;

  Future<void> rifresko() async {
    final out = <Kerkesa>[];
    gabim = null;
    for (final (nr, t) in _ids) {
      try {
        out.add(await depo.shiko(nr, t));
      } on Gabim catch (e) {
        if (e.kodi == 404) continue;
        gabim = e;
        out.addAll(miat.where((k) => k.nr == nr));
      }
    }
    miat = out;
    notifyListeners();
  }

  Future<int> dergo(Map<String, dynamic> k, Uint8List? foto) async {
    final r = await depo.krijo(k, foto);
    await _ruaj([(r['nr'] as int, r['token'] as String), ..._ids]);
    await rifresko();
    return r['nr'] as int;
  }

  Future<void> prano(int nr, int i) async {
    await depo.prano(nr, _token(nr), i);
    await rifresko();
  }

  Future<void> fshi(int nr) async {
    await depo.fshi(nr, _token(nr));
    await _ruaj(_ids.where((x) => x.$1 != nr).toList());
    await rifresko();
  }
}

late Klienti klienti;
