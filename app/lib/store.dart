import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'pajisja.dart';

/// Adresa e serverit: --dart-define=API=https://…
/// Pa të, aplikacioni punon me të dhëna prove që ruhen vetëm në pajisje.
const api = String.fromEnvironment('API');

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
  const Artikull(this.id, this.emri, this.foto, this.cmimi, {this.shenim = '', this.aktiv = true});
  Artikull.fromJson(Map<String, dynamic> j)
      : id = '${j['id']}',
        emri = j['emri'] as String,
        foto = Kerkesa.url(j['foto'] as String?) ?? '',
        cmimi = j['cmimi'] as int?,
        shenim = j['shenim'] as String? ?? '',
        aktiv = j['aktiv'] != false;
  final String id, emri, foto, shenim;
  final int? cmimi;
  final bool aktiv;
  Map<String, dynamic> toJson() => {'id': id, 'emri': emri, 'foto': foto, 'cmimi': cmimi, 'shenim': shenim, 'aktiv': aktiv};
}

/// Produktet, telefoni dhe Instagrami që i sheh klienti. I ndryshon ekipi te paneli.
class Dyqani {
  const Dyqani(this.produktet, {this.telefoni = '+38346998000', this.instagram = 'gjithckangakina'});
  Dyqani.fromJson(Map<String, dynamic> j)
      : this([for (final p in j['produktet'] as List) Artikull.fromJson(Map<String, dynamic>.from(p as Map))], telefoni: j['telefoni'] as String, instagram: j['instagram'] as String);
  final List<Artikull> produktet;
  final String telefoni, instagram;
  Map<String, dynamic> toJson() => {'produktet': [for (final p in produktet) p.toJson()], 'telefoni': telefoni, 'instagram': instagram};
}

const dyqaniFillestar = Dyqani([
  Artikull('1', 'Set dentar R4', 'assets/foto/dent.jpg', 290000, shenim: 'Vjen i zhdoganuar'),
  Artikull('2', 'Solarium horizontal', 'assets/foto/solh.jpg', 430000, shenim: 'Me doganë të paguar'),
  Artikull('3', 'Solarium vertikal', 'assets/foto/solv.jpg', 640000, shenim: 'Me doganë të paguar'),
  Artikull('4', 'Shirit për ecje', 'assets/foto/tread.jpg', null),
  Artikull('5', 'Projektor', 'assets/foto/proj.jpg', null),
]);

/// "+38346998000" → "+383 46 998 000"
String numri(String t) => RegExp(r'^\+383\d{8}$').hasMatch(t) ? '+383 ${t.substring(4, 6)} ${t.substring(6, 9)} ${t.substring(9)}' : t;

/// "gk 7kp2 a142" → "7KP2A142", që kodi të gjendet si do që shkruhet.
String kodiPaster(String t) {
  final s = t.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');
  return s.length == 10 && s.startsWith('GK') ? s.substring(2) : s;
}

class Oferta {
  const Oferta(this.price, {this.city = '', this.supplier = ''});
  Oferta.fromJson(Map<String, dynamic> j) : this(j['price'] as int, city: j['city'] as String? ?? '', supplier: j['supplier'] as String? ?? '');
  final int price;
  final String city, supplier;
  Map<String, dynamic> toJson() => {'price': price, 'city': city, 'supplier': supplier};
}

class Fatura {
  Fatura.fromJson(Map<String, dynamic> j)
      : nr = j['nr'] as String,
        data = j['data'] as String,
        kodi = j['kodi'] as String? ?? '',
        klienti = j['klienti'] as String? ?? '',
        titulli = j['titulli'] as String? ?? '',
        totali = j['totali'] as int? ?? 0,
        nenshkruar = j['nenshkruar'] == true;
  final String nr, data, kodi, klienti, titulli;
  final int totali;
  final bool nenshkruar;
}

/// Të dhënat e shitësit që dalin në faturë.
class Biznesi {
  const Biznesi({this.emri = 'Gjithçka nga Kina', this.nui = '', this.adresa = '', this.llogaria = ''});
  Biznesi.fromJson(Map<String, dynamic> j) : this(emri: j['emri'] as String, nui: j['nui'] as String? ?? '', adresa: j['adresa'] as String? ?? '', llogaria: j['llogaria'] as String? ?? '');
  final String emri, nui, adresa, llogaria;
  Map<String, dynamic> toJson() => {'emri': emri, 'nui': nui, 'adresa': adresa, 'llogaria': llogaria};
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
        photo = url(j['photo'] as String?),
        shenimi = j['shenimi_ekipit'] as String? ?? '',
        depotPhoto = url(j['depot_photo'] as String?),
        offers = [for (final o in j['offers'] as List? ?? []) Oferta.fromJson(Map<String, dynamic>.from(o as Map))],
        transport = j['transport'] as int? ?? 0,
        customs = j['customs'] as int? ?? 0,
        chosen = j['chosen'] as int?,
        arrin = j['arrin'] as String? ?? '',
        kodi = j['kodi'] as String? ?? '',
        klienti = j['klienti'] as String? ?? '',
        pajisja = j['pajisja'] as String? ?? '',
        fatura = j['fatura'] == null ? null : Fatura.fromJson(Map<String, dynamic>.from(j['fatura'] as Map)),
        dates = Map<String, String>.from(j['dates'] as Map? ?? {});

  static String? url(String? p) => p != null && p.startsWith('/') ? '$api$p' : p;

  final int nr, qty, transport, customs;
  final String status, title, link, note, name, phone, city, shenimi;

  /// Data kur pritet malli, "2027-01-30"; bosh kur s'dihet.
  final String arrin;

  /// GK-XXXX-XXXX: me të shihet ku është porosia.
  final String kodi;

  /// Pajisja nga ka ardhur kërkesa; bosh kur e ka shtuar ekipi.
  final String klienti, pajisja;

  /// I njëjti telefon = i njëjti klient. Kërkesat pa pajisje bashkohen me numrin e telefonit.
  String get celesiKlientit => klienti.isNotEmpty ? klienti : 'tel ${phone.replaceAll(RegExp(r'\D'), '')}';
  final bool biz, container;
  final String? photo, depotPhoto;
  final List<Oferta> offers;
  final int? chosen;
  final Map<String, String> dates;
  final Fatura? fatura;

  int get meELira {
    var b = 0;
    for (var i = 1; i < offers.length; i++) {
      if (offers[i].price < offers[b].price) b = i;
    }
    return b;
  }

  int total([int? i]) => offers.isEmpty ? 0 : offers[i ?? chosen ?? meELira].price + transport + customs;
  /// Ditët deri te arritja; null kur s'ka datë, ka kaluar ose malli ka mbërri.
  int? get dite {
    final d = DateTime.tryParse(arrin);
    if (d == null || status == 'delivered') return null;
    final n = DateTime.now();
    final x = DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(n.year, n.month, n.day)).inDays;
    return x > 0 ? x : null;
  }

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
  Future<Kerkesa> gjurmo(String kodi);
  Future<Kerkesa> prano(int nr, String token, int i);
  Future<void> fshi(int nr, String token);
  Future<void> hyr(String fjalekalimi);
  Future<void> dil();
  Future<List<Kerkesa>> lista();
  Future<Kerkesa> dergoOferte(int nr, List<Oferta> offers, int transport, int customs);
  Future<Kerkesa> gjendja(int nr, String status, {Uint8List? foto});

  Future<Dyqani> dyqani();
  Future<List<Artikull>> produktet();
  Future<void> ruajProduktin(Artikull a, {Uint8List? foto});
  Future<void> fshiProduktin(String id);
  Future<void> ruajKontaktin(String telefoni, String instagram);
  Future<void> ndrroFjalekalimin(String vjetri, String riu);
  Future<Kerkesa> krijoNgaEkipi(Map<String, dynamic> k, Uint8List? foto);
  Future<Kerkesa> pranoNgaEkipi(int nr, int i);
  Future<void> fshiNgaEkipi(int nr);
  Future<Kerkesa> shenimi(int nr, String text);
  Future<Kerkesa> arrin(int nr, String data);
  Future<void> pajisja(Map<String, dynamic> p);

  /// Krijon faturën ose i shton nënshkrimin e marrësit.
  Future<Kerkesa> beFature(int nr, {String emri = '', List<List<Offset>> vijat = const []});
  Future<List<Fatura>> faturat();
  Future<Fatura> nenshkruajTeEkipi(String fnr, String emri, List<List<Offset>> vijat);
  Future<Fatura> nenshkruajTeKlienti(int nr, String token, String emri, List<List<Offset>> vijat);

  /// [lloji] është "pdf" ose "png".
  Future<Uint8List> faturaEkipit(String fnr, String lloji);
  Future<Uint8List> faturaKlientit(int nr, String token, String lloji);
  Future<Biznesi> biznesi();
  Future<void> ruajBiznesin(Biznesi b);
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
      if (a.statusCode == 401 && ekipi && path != '/pajisja') await prefs.remove('ekipi');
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
  Future<Kerkesa> gjurmo(String kodi) async => _k(await _send('GET', '/gjurmo/${kodiPaster(kodi)}'));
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

  @override
  Future<Dyqani> dyqani() async => Dyqani.fromJson(await _send('GET', '/dyqani') as Map<String, dynamic>);
  @override
  Future<List<Artikull>> produktet() async =>
      [for (final p in await _send('GET', '/ekipi/produktet', ekipi: true) as List) Artikull.fromJson(p as Map<String, dynamic>)];
  @override
  Future<void> ruajProduktin(Artikull a, {Uint8List? foto}) => _send(a.id.isEmpty ? 'POST' : 'PUT', '/ekipi/produktet${a.id.isEmpty ? '' : '/${a.id}'}',
      ekipi: true, body: {'emri': a.emri, 'cmimi': a.cmimi, 'shenim': a.shenim, 'aktiv': a.aktiv, 'foto_re': _b(foto)});
  @override
  Future<void> fshiProduktin(String id) => _send('DELETE', '/ekipi/produktet/$id', ekipi: true);
  @override
  Future<void> ruajKontaktin(String t, String i) => _send('PUT', '/ekipi/kontakti', ekipi: true, body: {'telefoni': t, 'instagram': i});
  @override
  Future<void> ndrroFjalekalimin(String v, String r) async =>
      prefs.setString('ekipi', (await _send('POST', '/ekipi/fjalekalimi', ekipi: true, body: {'vjetri': v, 'riu': r}) as Map)['token'] as String);
  @override
  Future<Kerkesa> krijoNgaEkipi(Map<String, dynamic> k, Uint8List? foto) async =>
      _k(await _send('POST', '/ekipi/kerkesat', ekipi: true, body: {...k, 'photo': _b(foto)}));
  @override
  Future<Kerkesa> pranoNgaEkipi(int nr, int i) async => _k(await _send('POST', '/ekipi/kerkesat/$nr/prano', ekipi: true, body: {'i': i}));
  @override
  Future<void> fshiNgaEkipi(int nr) => _send('DELETE', '/ekipi/kerkesat/$nr', ekipi: true);
  @override
  Future<Kerkesa> shenimi(int nr, String t) async => _k(await _send('PUT', '/ekipi/kerkesat/$nr/shenimi', ekipi: true, body: {'text': t}));
  @override
  Future<Kerkesa> arrin(int nr, String d) async => _k(await _send('PUT', '/ekipi/kerkesat/$nr/arrin', ekipi: true, body: {'data': d}));
  @override
  Future<void> pajisja(Map<String, dynamic> p) => _send('POST', '/pajisja', ekipi: hyre, body: p);

  @override
  Future<Kerkesa> beFature(int nr, {String emri = '', List<List<Offset>> vijat = const []}) async =>
      _k(await _send('POST', '/ekipi/kerkesat/$nr/fatura', ekipi: true, body: _nenshkrimi(emri, vijat)));
  Map<String, dynamic> _nenshkrimi(String emri, List<List<Offset>> vijat) => {
        'emri': emri,
        'vijat': [for (final v in vijat) [for (final p in v) [p.dx, p.dy]]],
      };
  @override
  Future<Fatura> nenshkruajTeEkipi(String fnr, String emri, List<List<Offset>> vijat) async =>
      Fatura.fromJson(await _send('POST', '/ekipi/faturat/$fnr/nenshkrimi', ekipi: true, body: _nenshkrimi(emri, vijat)) as Map<String, dynamic>);
  @override
  Future<Fatura> nenshkruajTeKlienti(int nr, String token, String emri, List<List<Offset>> vijat) async =>
      Fatura.fromJson(await _send('POST', '/kerkesat/$nr/fatura/nenshkrimi', token: token, body: _nenshkrimi(emri, vijat)) as Map<String, dynamic>);
  @override
  Future<List<Fatura>> faturat() async => [for (final f in await _send('GET', '/ekipi/faturat', ekipi: true) as List) Fatura.fromJson(f as Map<String, dynamic>)];

  Future<Uint8List> _skedari(String path, Map<String, String> h) async {
    final http.Response a;
    try {
      a = await _c.get(Uri.parse('$api$path'), headers: h).timeout(const Duration(seconds: 40));
    } on Exception {
      throw Gabim('Nuk ka lidhje. Kontrollo internetin dhe provo përsëri.');
    }
    if (a.statusCode != 200) throw Gabim(a.statusCode == 404 ? 'Fatura nuk u gjet.' : 'Diçka shkoi keq. Provo përsëri.', a.statusCode);
    return a.bodyBytes;
  }

  @override
  Future<Uint8List> faturaEkipit(String fnr, String lloji) => _skedari('/ekipi/faturat/$fnr.$lloji', {'Authorization': 'Bearer ${prefs.getString('ekipi') ?? ''}'});
  @override
  Future<Uint8List> faturaKlientit(int nr, String token, String lloji) => _skedari('/kerkesat/$nr/fatura.$lloji', {'X-Token': token});
  @override
  Future<Biznesi> biznesi() async => Biznesi.fromJson(await _send('GET', '/ekipi/biznesi', ekipi: true) as Map<String, dynamic>);
  @override
  Future<void> ruajBiznesin(Biznesi b) => _send('PUT', '/ekipi/biznesi', ekipi: true, body: b.toJson());
}

/// Të njëjtat rregulla si serveri, por gjithçka rri në këtë pajisje.
class ProveDepo implements Depo {
  ProveDepo(this.prefs) {
    final s = prefs.getString('prove');
    final d = prefs.getString('prove_dyqani');
    _dyqani = d == null ? dyqaniFillestar : Dyqani.fromJson(jsonDecode(d) as Map<String, dynamic>);
    _all = s == null ? _shembujt() : [for (final m in jsonDecode(s) as List) Map<String, dynamic>.from(m as Map)];
  }
  final SharedPreferences prefs;
  late final List<Map<String, dynamic>> _all;
  late Dyqani _dyqani;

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
        'offers': [for (final o in of) o.toJson()], 'transport': tr, 'customs': dg, 'chosen': z, 'arrin': i >= 4 && i < 8 ? DateTime.now().add(Duration(days: 45 - d)).toIso8601String().substring(0, 10) : '',
        'dates': {for (var s = 0; s <= i; s++) if (s != 1 || i == 1) rrjedha[s]: _para((d - s * 3).clamp(0, 99))}, 'token': 'prove', 'kodi': 'GK-7KP2-A$nr', //
        'klienti': nr.isEven ? 'a' : 'b', 'pajisja': nr.isEven ? 'iPhone 15 Pro, iOS 26.1' : 'Samsung SM-S918B, Android 16',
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
    final art = _dyqani.produktet.where((a) => a.id == k['catalog']).firstOrNull;
    final m = <String, dynamic>{
      ...k, 'nr': nr, 'kodi': 'GK-7KP2-A$nr', 'klienti': k['pajisja_id'] ?? '', 'token': 'prove', 'status': 'new', 'photo': _d(foto) ?? art?.foto, 'depot_photo': null, 'offers': <dynamic>[], //
      'transport': 0, 'customs': 0, 'chosen': null, 'dates': <String, String>{'new': DateTime.now().toIso8601String()},
    };
    _all.insert(0, m);
    await _ruaj();
    return m;
  }

  @override
  Future<Kerkesa> shiko(int nr, String token) async => Kerkesa.fromJson(_m(nr));
  @override
  Future<Kerkesa> gjurmo(String kodi) async => Kerkesa.fromJson(_all.firstWhere((m) => kodiPaster(m['kodi'] as String? ?? '') == kodiPaster(kodi),
      orElse: () => throw Gabim('Ky kod nuk ekziston. Kontrollo shkronjat.', 404)));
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

  Future<void> _ruajDyqanin(Dyqani d) {
    _dyqani = d;
    return prefs.setString('prove_dyqani', jsonEncode(d.toJson()));
  }

  @override
  Future<Dyqani> dyqani() async =>
      Dyqani([for (final p in _dyqani.produktet) if (p.aktiv) p], telefoni: _dyqani.telefoni, instagram: _dyqani.instagram);
  @override
  Future<List<Artikull>> produktet() async => _dyqani.produktet;
  @override
  Future<void> ruajProduktin(Artikull a, {Uint8List? foto}) {
    final l = [..._dyqani.produktet], i = l.indexWhere((x) => x.id == a.id);
    if (i < 0 && foto == null) throw Gabim('Shto një foto të produktit.');
    final n = Artikull(i < 0 ? '${DateTime.now().microsecondsSinceEpoch}' : a.id, a.emri, _d(foto) ?? l[i].foto, a.cmimi, shenim: a.shenim, aktiv: a.aktiv);
    i < 0 ? l.add(n) : l[i] = n;
    return _ruajDyqanin(Dyqani(l, telefoni: _dyqani.telefoni, instagram: _dyqani.instagram));
  }

  @override
  Future<void> fshiProduktin(String id) =>
      _ruajDyqanin(Dyqani([for (final p in _dyqani.produktet) if (p.id != id) p], telefoni: _dyqani.telefoni, instagram: _dyqani.instagram));
  @override
  Future<void> ruajKontaktin(String t, String i) => _ruajDyqanin(Dyqani(_dyqani.produktet, telefoni: t, instagram: i));
  @override
  Future<void> ndrroFjalekalimin(String v, String r) async => throw Gabim("Versioni prove s'ka fjalëkalim.");
  @override
  Future<Kerkesa> krijoNgaEkipi(Map<String, dynamic> k, Uint8List? foto) async => Kerkesa.fromJson(await krijo(k, foto));
  @override
  Future<Kerkesa> pranoNgaEkipi(int nr, int i) => prano(nr, '', i);
  @override
  Future<void> fshiNgaEkipi(int nr) => fshi(nr, '');
  @override
  Future<Kerkesa> shenimi(int nr, String t) async {
    final m = _m(nr)..['shenimi_ekipit'] = t.trim();
    await _ruaj();
    return Kerkesa.fromJson(m);
  }

  @override
  Future<Kerkesa> arrin(int nr, String d) async {
    final m = _m(nr)..['arrin'] = d;
    await _ruaj();
    return Kerkesa.fromJson(m);
  }

  @override
  Future<void> pajisja(Map<String, dynamic> p) async {}

  @override
  Future<Kerkesa> beFature(int nr, {String emri = '', List<List<Offset>> vijat = const []}) async {
    final m = _m(nr), k = Kerkesa.fromJson(m), f = m['fatura'] as Map?;
    if (k.status != 'delivered') throw Gabim('Fatura bëhet kur malli të jetë dorëzuar.');
    if (f?['nenshkruar'] == true) throw Gabim('Fatura është nënshkruar tashmë.');
    final data = f?['data'] as String? ?? DateTime.now().toIso8601String();
    m['fatura'] = <String, dynamic>{
      'nr': f?['nr'] ?? '${data.substring(0, 4)}-${'${_all.where((x) => x['fatura'] != null).length + 1}'.padLeft(4, '0')}', //
      'data': data, 'kodi': k.kodi, 'klienti': k.name, 'titulli': k.title, 'totali': k.total(), 'nenshkruar': vijat.isNotEmpty,
    };
    await _ruaj();
    return Kerkesa.fromJson(m);
  }

  @override
  Future<List<Fatura>> faturat() async => [for (final m in _all) if (m['fatura'] != null) Fatura.fromJson(Map<String, dynamic>.from(m['fatura'] as Map))];

  @override
  Future<Fatura> nenshkruajTeEkipi(String fnr, String emri, List<List<Offset>> vijat) async {
    final m = _all.firstWhere((m) => (m['fatura'] as Map?)?['nr'] == fnr, orElse: () => throw Gabim('Fatura nuk u gjet.'));
    return (await beFature(m['nr'] as int, emri: emri, vijat: vijat)).fatura!;
  }

  @override
  Future<Fatura> nenshkruajTeKlienti(int nr, String token, String emri, List<List<Offset>> vijat) async => (await beFature(nr, emri: emri, vijat: vijat)).fatura!;

  // PDF-në e bën serveri; versioni prove e tregon një faturë shembull.
  @override
  Future<Uint8List> faturaEkipit(String fnr, String lloji) async {
    final n = _all.any((m) => (m['fatura'] as Map?)?['nr'] == fnr && (m['fatura'] as Map)['nenshkruar'] == true);
    return Uint8List.sublistView(await rootBundle.load('assets/shembull/fatura${n ? '-nenshkruar' : ''}.$lloji'));
  }

  @override
  Future<Uint8List> faturaKlientit(int nr, String token, String lloji) => faturaEkipit((_m(nr)['fatura'] as Map?)?['nr'] as String? ?? '', lloji);
  @override
  Future<Biznesi> biznesi() async {
    final s = prefs.getString('prove_biznesi');
    return s == null ? const Biznesi() : Biznesi.fromJson(jsonDecode(s) as Map<String, dynamic>);
  }

  @override
  Future<void> ruajBiznesin(Biznesi b) => prefs.setString('prove_biznesi', jsonEncode(b.toJson()));
}

/// Gjendja e aplikacionit për klientin: kërkesat e veta dhe të dhënat që mos t'i shkruajë dy herë.
class Klienti extends ChangeNotifier {
  Klienti(this.prefs) : depo = api.isEmpty ? ProveDepo(prefs) : ServerDepo(prefs) {
    // Hapet menjëherë me produktet e fundit, edhe pa internet.
    final s = prefs.getString('dyqani');
    if (s != null) dyqani = Dyqani.fromJson(jsonDecode(s) as Map<String, dynamic>);
  }
  final SharedPreferences prefs;
  final Depo depo;
  Dyqani dyqani = dyqaniFillestar;
  List<Kerkesa> miat = [];
  Object? gabim;

  List<(int, String)> get _ids => [
        for (final s in prefs.getStringList('miat') ?? <String>[])
          if (s.split('|') case [final a, final b]) (int.parse(a), b),
      ];
  String _token(int nr) => _ids.firstWhere((x) => x.$1 == nr, orElse: () => (nr, '')).$2;
  Future<void> _ruaj(List<(int, String)> l) => prefs.setStringList('miat', [for (final x in l) '${x.$1}|${x.$2}']);

  List<(int, String)> get celesat => _ids;
  String celesi(int nr) => _token(nr);

  int get presin => miat.where((k) => k.status == 'offered').length;

  Future<void> rifreskoDyqanin() async {
    try {
      dyqani = await depo.dyqani();
      await prefs.setString('dyqani', jsonEncode(dyqani.toJson()));
      notifyListeners();
    } on Gabim {
      return; // Mbeten produktet e fundit që i kemi.
    }
  }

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
    final r = await depo.krijo({...k, 'pajisja_id': pajisjaId(prefs), 'pajisja': await pajisjaEmri()}, foto);
    await _ruaj([(r['nr'] as int, r['token'] as String), ..._ids]);
    await rifresko();
    return r['nr'] as int;
  }

  Future<void> prano(int nr, int i) async {
    await depo.prano(nr, _token(nr), i);
    await rifresko();
  }

  Future<Fatura> nenshkruaj(int nr, String emri, List<List<Offset>> vijat) async {
    final f = await depo.nenshkruajTeKlienti(nr, _token(nr), emri, vijat);
    await rifresko();
    return f;
  }

  Future<Uint8List> fatura(int nr, String lloji) => depo.faturaKlientit(nr, _token(nr), lloji);

  Future<void> fshi(int nr) async {
    await depo.fshi(nr, _token(nr));
    await _ruaj(_ids.where((x) => x.$1 != nr).toList());
    await rifresko();
  }
}

late Klienti klienti;
