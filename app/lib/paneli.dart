import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import 'klienti.dart';
import 'menaxhimi.dart';
import 'njoftimet.dart';
import 'fatura.dart';
import 'store.dart';
import 'theme.dart';

/// Hyrja dhe paneli i ekipit. Në Mac dhe Windows është ekrani i parë.
class Ekipi extends StatefulWidget {
  const Ekipi({super.key});
  @override
  State<Ekipi> createState() => _EkipiState();
}

class _EkipiState extends State<Ekipi> {
  final f = TextEditingController();
  bool busy = false;
  late bool hyre = klienti.depo.hyre;

  @override
  void dispose() {
    f.dispose();
    super.dispose();
  }

  Future<void> _hyr() async {
    setState(() => busy = true);
    try {
      await klienti.depo.hyr(f.text);
      f.clear();
      hyre = true;
      unawaited(Njoftimet.i.gjendja.value == 'papyetur' ? Njoftimet.i.lejo() : Njoftimet.i.sinkronizo());
    } on Gabim catch (e) {
      if (mounted) njofto(context, e);
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    if (hyre) return Paneli(onDil: () => setState(() => hyre = false));
    final prove = klienti.depo.prove, pop = Navigator.canPop(context);
    return Scaffold(
      backgroundColor: blue,
      appBar: pop ? AppBar(backgroundColor: blue, surfaceTintColor: blue, foregroundColor: Colors.white) : null,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Align(alignment: Alignment.centerLeft, child: Logo(h: 54, mark: lime, text: Colors.white)),
              const SizedBox(height: 40),
              Text('Krejt kërkesat\nnë një vend.', style: titull(50, c: Colors.white)),
              const SizedBox(height: 28),
              if (prove)
                Text('Version prove me kërkesa shembull. Asgjë nuk del nga kjo pajisje.', style: ts(17, c: Colors.white))
              else
                TextField(controller: f, obscureText: true, autofocus: true, onSubmitted: (_) => _hyr(), style: ts(18, w: 650), decoration: const InputDecoration(labelText: 'Fjalëkalimi i ekipit')),
              const SizedBox(height: 16),
              Buton(prove ? 'Hap panelin' : 'Hyr', busy: busy, onTap: _hyr),
            ]),
          ),
        ),
      ),
    );
  }
}

const _pjeset = [
  ('Kërkesat', Icons.inbox_outlined, ['new', 'searching', 'offered']),
  ('Dërgesat', Icons.local_shipping_outlined, ['accepted', 'paid', 'depot', 'transit', 'customs']),
  ('Arkivi', Icons.archive_outlined, ['delivered', 'cancelled']),
  ('Faturat', Icons.receipt_long_outlined, <String>[]),
  ('Produktet', Icons.sell_outlined, <String>[]),
  ('Klientët', Icons.people_outline_sharp, <String>[]),
  ('Cilësimet', Icons.tune_sharp, <String>[]),
];

class Paneli extends StatefulWidget {
  const Paneli({super.key, required this.onDil});
  final VoidCallback onDil;
  @override
  State<Paneli> createState() => _PaneliState();
}

class _PaneliState extends State<Paneli> {
  List<Kerkesa>? krejt;
  Object? gabim;
  int pjesa = 0;
  int? hapur;
  final kerkimi = TextEditingController();
  String kerko = '';
  Timer? timer;

  @override
  void initState() {
    super.initState();
    _merr();
    if (!klienti.depo.prove) timer = Timer.periodic(const Duration(seconds: 20), (_) => _merr());
  }

  @override
  void dispose() {
    timer?.cancel();
    kerkimi.dispose();
    super.dispose();
  }

  Future<void> _merr() async {
    try {
      final l = await klienti.depo.lista();
      if (!mounted) return;
      final fundit = klienti.prefs.getInt('ekipi_fundit') ?? 0, para = krejt;
      final reja = [for (final k in l) if (k.nr > fundit && k.status == 'new') k];
      final max = l.fold(fundit, (a, k) => k.nr > a ? k.nr : a);
      if (max > fundit) await klienti.prefs.setInt('ekipi_fundit', max);
      if (!mounted) return;
      setState(() {
        krejt = l;
        gabim = null;
      });
      // Paneli është i hapur: tingull dhe shirit, pa pas nevojë me e rifresku.
      if (para != null && reja.isNotEmpty) {
        unawaited(SystemSound.play(SystemSoundType.alert));
        njofto(context, reja.length == 1 ? 'Kërkesë e re nga ${reja.first.name}: ${reja.first.title}' : '${reja.length} kërkesa të reja');
      }
    } on Gabim catch (e) {
      if (!mounted) return;
      if (e.kodi == 401) return widget.onDil();
      setState(() => gabim = e);
    }
  }

  void _ndryshoi(Kerkesa? k) {
    setState(() {
      krejt = [for (final x in krejt!) if (x.nr != (k?.nr ?? hapur)) x else if (k != null) k];
      if (k != null) pjesa = _pjeset.indexWhere((p) => p.$3.contains(k.status));
      if (k == null) hapur = null;
    });
    klienti.rifresko();
  }

  Future<void> _reja() async {
    final k = await Navigator.push<Kerkesa>(context, MaterialPageRoute(builder: (_) => const KerkesaRe(ekipi: true)));
    if (k == null || !mounted) return;
    setState(() {
      krejt = [k, ...?krejt];
      pjesa = 0;
      hapur = k.nr;
      kerko = '';
      kerkimi.clear();
    });
  }

  void _shko(int i) => setState(() {
        pjesa = i;
        hapur = null;
      });

  Future<void> _dil() async {
    await klienti.depo.dil();
    unawaited(Njoftimet.i.sinkronizo());
    if (mounted) widget.onDil();
  }

  int _nr(List<String> s) => krejt?.where((k) => s.contains(k.status)).length ?? 0;

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width, gjere = w >= 1000;
    final q = kerko.toLowerCase();
    final l = (krejt ?? [])
        .where((k) => q.isNotEmpty ? _perputhet(k, q) : _pjeset[pjesa].$3.contains(k.status))
        .toList();
    final k = krejt?.where((x) => x.nr == hapur).firstOrNull;
    final lista = krejt == null
        ? Center(child: gabim == null ? const CircularProgressIndicator(color: blue) : Text('$gabim', style: ts(17)))
        : l.isEmpty
            ? Align(alignment: Alignment.topLeft, child: Text(q.isEmpty ? "S'ka asgjë këtu." : "S'u gjet asgjë.", style: ts(17, c: mut)))
            : ListView.builder(itemCount: l.length, itemBuilder: (_, i) => _Rreshti(l[i], on: gjere && l[i].nr == hapur, ngushte: w < 1240, onTap: () => _hap(l[i], gjere)));
    final porosi = pjesa < 3;
    final titulli = Text(_pjeset[pjesa].$1, style: titull(gjere ? 40 : 34));
    final koka = Row(children: [
      Expanded(child: titulli),
      if (gjere) SizedBox(width: 240, child: _kerkimi()),
      IconButton(tooltip: 'Rifresko', onPressed: _merr, icon: const Icon(Icons.refresh_sharp)),
      const SizedBox(width: 4),
      SizedBox(width: gjere ? 172 : 176, child: Buton('Kërkesë e re', h: 48, bg: ink, fg: Colors.white, icon: Icons.add_sharp, onTap: _reja)),
    ]);
    final mesi = switch (pjesa) {
      3 => const Faturat(),
      4 => const Produktet(),
      5 => Klientet(krejt ?? [], onHap: (k) {
          setState(() => pjesa = _pjeset.indexWhere((p) => p.$3.contains(k.status)));
          _hap(k, gjere);
        }),
      6 => Cilesimet(onDil: _dil),
      _ => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          koka,
          const SizedBox(height: 14),
          if (!gjere) ...[_kerkimi(), const SizedBox(height: 10)],
          if (gjere && pjesa == 0 && kerko.isEmpty) ...[_shifrat(), const SizedBox(height: 12)],
          if (kerko.isNotEmpty)
            Row(children: [
              Expanded(child: Text('Rezultatet për "$kerko"', style: ts(16, w: 650))),
              Link('Pastro', onTap: () => setState(() {
                    kerko = '';
                    kerkimi.clear();
                  })),
            ]),
          if (gabim != null && krejt != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text('$gabim', style: ts(16, w: 600))),
          Expanded(child: lista),
        ]),
    };
    if (!gjere) {
      return Scaffold(
        appBar: AppBar(title: const Text('Paneli i ekipit'), actions: [IconButton(tooltip: 'Dil', onPressed: _dil, icon: const Icon(Icons.logout_sharp))]),
        body: Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
            child: porosi ? mesi : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [titulli, const SizedBox(height: 14), Expanded(child: mesi)])),
        bottomNavigationBar: Container(
          color: blue,
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: 58,
              child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.all(6), children: [
                for (final (i, p) in _pjeset.indexed)
                  Material(
                    color: i == pjesa ? lime : blue,
                    child: InkWell(
                      onTap: () => _shko(i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Center(child: Text(i < 3 ? '${p.$1} ${_nr(p.$3)}' : p.$1, textScaler: TextScaler.noScaling, style: ts(16, w: 750, c: i == pjesa ? ink : Colors.white))),
                      ),
                    ),
                  ),
              ]),
            ),
          ),
        ),
      );
    }
    return Scaffold(
      body: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          width: 216,
          color: blue,
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 40, 16, 20), children: [
            const Align(alignment: Alignment.centerLeft, child: Logo(h: 42, mark: lime, text: Colors.white)),
            const SizedBox(height: 34),
            for (final (i, p) in _pjeset.indexed)
              Padding(
                padding: EdgeInsets.only(bottom: i == 2 ? 28 : 6),
                child: Material(
                  color: i == pjesa ? lime : blue,
                  child: InkWell(
                    onTap: () => _shko(i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
                      child: Row(children: [
                        Icon(p.$2, size: 22, color: i == pjesa ? ink : Colors.white),
                        const SizedBox(width: 11),
                        Expanded(child: Text(p.$1, style: ts(17, w: 700, c: i == pjesa ? ink : Colors.white))),
                        if (i < 3) Text('${_nr(p.$3)}', style: ts(17, w: 850, c: i == pjesa ? ink : Colors.white)),
                      ]),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 24),
            if (klienti.depo.prove) Padding(padding: const EdgeInsets.only(left: 12), child: Text('Version prove, me kërkesa shembull', style: ts(14, c: Colors.white))),
            Align(alignment: Alignment.centerLeft, child: Link('Dil', c: Colors.white, onTap: _dil)),
          ]),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(28, 34, 28, 0),
            child: porosi ? mesi : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [titulli, const SizedBox(height: 20), Expanded(child: mesi)]),
          ),
        ),
        if (porosi)
          Container(
            width: 430,
            color: Colors.white,
            child: k == null
                ? Padding(padding: const EdgeInsets.fromLTRB(28, 46, 28, 0), child: Text('Zgjidh një kërkesë për ta hapur.', style: ts(17, c: mut)))
                : Detajet(k, key: ValueKey('${k.nr} ${k.status}'), onChanged: _ndryshoi),
          ),
      ]),
    );
  }

  /// Kërkon te numri, kodi (me ose pa viza), produkti dhe klienti.
  static bool _perputhet(Kerkesa k, String q) {
    final kod = kodiPaster(q);
    return '${k.nr} ${k.title} ${k.name} ${k.phone} ${k.city} ${k.kodi} ${k.pajisja}'.toLowerCase().contains(q) || kod.length >= 4 && kodiPaster(k.kodi).contains(kod);
  }

  Widget _kerkimi() => TextField(
        controller: kerkimi,
        onChanged: (v) => setState(() => kerko = v),
        style: ts(16, w: 600),
        decoration: const InputDecoration(hintText: 'Kodi, emri, telefoni', prefixIcon: Icon(Icons.search_sharp), isDense: true),
      );

  Widget _shifrat() {
    final tash = DateTime.now();
    final muaji = (krejt ?? []).where((k) {
      final d = DateTime.tryParse(k.dates['accepted'] ?? '')?.toLocal();
      return k.status != 'cancelled' && d != null && d.year == tash.year && d.month == tash.month;
    }).fold(0, (a, k) => a + k.total());
    Widget s(String n, String t) => Expanded(
          child: Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 10, 12, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              FittedBox(fit: BoxFit.scaleDown, child: Text(n, style: titull(34))),
              const SizedBox(height: 4),
              Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(15, c: mut)),
            ]),
          ),
        );
    return Row(children: [
      s('${_nr(const ['new', 'searching'])}', 'presin ofertë'),
      const SizedBox(width: 8),
      s('${_nr(const ['paid', 'depot', 'transit', 'customs'])}', 'në rrugë'),
      const SizedBox(width: 8),
      s(euro(muaji), 'pranuar këtë muaj'),
    ]);
  }

  void _hap(Kerkesa k, bool gjere) {
    setState(() => hapur = k.nr);
    if (gjere) return;
    shko(
      context,
      StatefulBuilder(
        builder: (c, set) {
          final x = krejt!.where((e) => e.nr == k.nr).firstOrNull;
          if (x == null) return const Scaffold();
          return Scaffold(
            backgroundColor: Colors.white,
            appBar: AppBar(title: Text('Kërkesa ${k.nr}')),
            body: SafeArea(child: Detajet(x, key: ValueKey('${x.nr} ${x.status}'), onChanged: (n) {
              _ndryshoi(n);
              n == null ? Navigator.pop(c) : set(() {});
            })),
          );
        },
      ),
    );
  }
}

class _Rreshti extends StatelessWidget {
  const _Rreshti(this.k, {required this.on, required this.ngushte, required this.onTap});
  final Kerkesa k;
  final bool on, ngushte;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: on ? lime : Colors.white,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(children: [
                Container(width: 60, height: 60, color: off, child: Foto(k.photo)),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(k.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(17.5, w: 750, ls: -.01)),
                    Text('Nr. ${k.nr}, ${k.sasia}${k.container ? ', kontejner' : ''}, ${k.kodi}', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(15, c: on ? ink : mut)),
                    if (ngushte) Padding(padding: const EdgeInsets.only(top: 5), child: Gjendja(k.status)),
                  ]),
                ),
                if (!ngushte) ...[
                  Text(dita(k.dates['new']), style: ts(15, c: on ? ink : mut)),
                  const SizedBox(width: 18),
                  SizedBox(width: 164, child: Align(alignment: Alignment.centerLeft, child: Gjendja(k.status))),
                ],
              ]),
            ),
          ),
        ),
      );
}

// ---------- detajet dhe oferta ----------
class Detajet extends StatefulWidget {
  const Detajet(this.k, {super.key, required this.onChanged});
  final Kerkesa k;

  /// null = kërkesa u fshi.
  final ValueChanged<Kerkesa?> onChanged;
  @override
  State<Detajet> createState() => _DetajetState();
}

class _DetajetState extends State<Detajet> {
  Kerkesa get k => widget.k;
  late final rr = [
    if (k.offers.isEmpty) _R() else for (final o in k.offers) _R(o.price, o.city, o.supplier),
  ];
  String _t(int c) => c == 0 ? '' : euro(c).replaceAll(' €', '');
  late final tr = TextEditingController(text: _t(k.transport)), dg = TextEditingController(text: _t(k.customs));
  late final shenimi = TextEditingController(text: k.shenimi);
  bool busy = false;

  @override
  void dispose() {
    shenimi.dispose();
    for (final r in rr) {
      r.dispose();
    }
    tr.dispose();
    dg.dispose();
    super.dispose();
  }

  Future<void> _bej(Future<Kerkesa> Function() f, String msg) async {
    setState(() => busy = true);
    try {
      final n = await f();
      if (mounted) njofto(context, msg);
      widget.onChanged(n);
    } on Gabim catch (e) {
      if (mounted) njofto(context, e);
    }
    if (mounted) setState(() => busy = false);
  }

  int? get _tr => tr.text.trim().isEmpty ? 0 : cent(tr.text);
  int? get _dg => dg.text.trim().isEmpty ? 0 : cent(dg.text);
  int? get _mini {
    final l = [for (final r in rr) cent(r.cmimi.text)].whereType<int>().where((x) => x > 0);
    return l.isEmpty ? null : l.reduce((a, b) => a < b ? a : b);
  }

  Future<void> _oferta() async {
    final o = <Oferta>[];
    for (final r in rr) {
      final c = cent(r.cmimi.text);
      if (c == null || c == 0) return njofto(context, 'Shkruaj çmimin te çdo furnitor, p.sh. 118 ose 118,50.');
      o.add(Oferta(c, city: r.qyteti.text.trim(), supplier: r.emri.text.trim()));
    }
    final (t, d) = (_tr, _dg);
    if (t == null || d == null) return njofto(context, 'Transporti dhe dogana duhet të jenë shuma, p.sh. 42.');
    await _bej(() => klienti.depo.dergoOferte(k.nr, o, t, d), 'Oferta iu dërgua klientit.');
  }

  Future<void> _foto() async {
    final f = await zgjidhFoto(context, ImageSource.gallery);
    if (f != null) await _bej(() => klienti.depo.gjendja(k.nr, k.status, foto: f), 'Fotoja iu shtua porosisë.');
  }

  Future<void> _data() async {
    final sot = DateUtils.dateOnly(DateTime.now()), d = DateTime.tryParse(k.arrin);
    final x = await showDatePicker(
      context: context,
      initialDate: d != null && !d.isBefore(sot) ? d : sot.add(const Duration(days: 30)),
      firstDate: sot,
      lastDate: sot.add(const Duration(days: 365)),
      helpText: 'Kur pritet?',
    );
    if (x != null) await _bej(() => klienti.depo.arrin(k.nr, x.toIso8601String().substring(0, 10)), 'Klienti e sheh sa ditë kanë mbetur.');
  }

  Future<void> _anulo() async {
    if (await pyet(context, 'Ta anulojmë?', 'Klienti e sheh që kërkesa ${k.nr} u anulua.', 'Anuloje')) {
      await _bej(() => klienti.depo.gjendja(k.nr, 'cancelled'), 'Kërkesa u anulua.');
    }
  }

  Future<void> _fshi() async {
    if (!await pyet(context, 'Ta fshijmë?', 'Kërkesa ${k.nr} dhe të dhënat e klientit fshihen dhe nuk kthehen.', 'Fshije')) return;
    try {
      await klienti.depo.fshiNgaEkipi(k.nr);
      widget.onChanged(null);
    } on Gabim catch (e) {
      if (mounted) njofto(context, e);
    }
  }

  void _hapFaturen(Kerkesa x) => Navigator.push(
      context, MaterialPageRoute<void>(builder: (_) => FaturaFaqja(
                x.fatura!,
                merr: (t) => klienti.depo.faturaEkipit(x.fatura!.nr, t),
                nenshkruaj: (e, v) async {
                  final n = await klienti.depo.beFature(x.nr, emri: e, vijat: v);
                  widget.onChanged(n);
                  return n.fatura!;
                },
              )));

  Future<void> _fatura() async {
    setState(() => busy = true);
    try {
      final n = await klienti.depo.beFature(k.nr);
      widget.onChanged(n);
      if (mounted) _hapFaturen(n);
    } on Gabim catch (e) {
      if (mounted) njofto(context, e);
    }
    if (mounted) setState(() => busy = false);
  }

  Widget _rr(String a, String b) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [SizedBox(width: 104, child: Text(a, style: ts(16, c: mut))), Expanded(child: SelectableText(b, style: ts(16, w: 650)))]),
      );

  Widget _fu(TextEditingController c, String l, {bool shuma = false}) => TextField(
        controller: c,
        enabled: !busy,
        onChanged: (_) => setState(() {}),
        keyboardType: shuma ? const TextInputType.numberWithOptions(decimal: true) : null,
        style: ts(17, w: 700),
        decoration: InputDecoration(labelText: l, suffixText: shuma ? '€' : null, isDense: true, fillColor: off),
      );

  @override
  Widget build(BuildContext context) {
    final ofertohet = const ['new', 'searching', 'offered'].contains(k.status);
    final i = rrjedha.indexOf(k.status);
    final tjetri = i >= 3 && i < rrjedha.length - 1 ? rrjedha[i + 1] : null;
    final m = _mini;
    return ListView(padding: const EdgeInsets.fromLTRB(26, 30, 26, 30), children: [
      Container(height: 210, color: off, padding: const EdgeInsets.all(8), child: Foto(k.photo, fit: BoxFit.contain, label: k.title)),
      const SizedBox(height: 16),
      Text(k.title, style: titull(30)),
      const SizedBox(height: 10),
      Align(alignment: Alignment.centerLeft, child: Gjendja(k.status)),
      if (k.kodi.isNotEmpty) KodiPorosise(k.kodi, bg: off),
      const SizedBox(height: 12),
      _rr('Sasia', '${k.sasia}, ${k.container ? 'kontejner' : 'pako'}'),
      _rr('Klienti', '${k.name}, ${k.biz ? 'biznes' : 'shtëpi'}'),
      _rr('Telefoni', k.phone),
      _rr('Qyteti', k.city),
      _rr('Pajisja', k.pajisja.isEmpty ? 'Shtuar nga ekipi' : k.pajisja),
      if (k.note.isNotEmpty) _rr('Shënimi', k.note),
      if (k.link.isNotEmpty) Align(alignment: Alignment.centerLeft, child: Link('Hap linkun e produktit', onTap: () => hapLink(context, k.link))),
      const SizedBox(height: 10),
      TextField(
        controller: shenimi,
        minLines: 1,
        maxLines: 5,
        onChanged: (_) => setState(() {}),
        style: ts(16, w: 600),
        decoration: const InputDecoration(labelText: 'Shënim vetëm për ekipin', isDense: true, fillColor: off),
      ),
      if (shenimi.text.trim() != k.shenimi)
        Align(alignment: Alignment.centerLeft, child: Link('Ruaje shënimin', onTap: busy ? null : () => _bej(() => klienti.depo.shenimi(k.nr, shenimi.text), 'Shënimi u ruajt.'))),
      const SizedBox(height: 18),
      if (ofertohet) ...[
        Text('Oferta', style: ts(22, w: 850, ls: -.02)),
        Text('Çmimi vlen për krejt sasinë. Emrin e furnitorit e sheh vetëm ekipi.', style: ts(15, c: mut)),
        const SizedBox(height: 12),
        for (final (n, r) in rr.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(children: [
              Expanded(flex: 5, child: _fu(r.emri, 'Furnitori ${'ABCDE'[n]}')),
              const SizedBox(width: 6),
              Expanded(flex: 4, child: _fu(r.qyteti, 'Qyteti')),
              const SizedBox(width: 6),
              Expanded(flex: 4, child: _fu(r.cmimi, 'Çmimi', shuma: true)),
              if (rr.length > 1) SizedBox(width: 36, child: IconButton(padding: EdgeInsets.zero, tooltip: 'Hiqe', onPressed: () => setState(() => rr.removeAt(n).dispose()), icon: const Icon(Icons.close_sharp, size: 20))),
            ]),
          ),
        if (rr.length < 5) Align(alignment: Alignment.centerLeft, child: Link('Shto furnitor', onTap: () => setState(() => rr.add(_R())))),
        const SizedBox(height: 4),
        Row(children: [Expanded(child: _fu(tr, 'Transporti', shuma: true)), const SizedBox(width: 6), Expanded(child: _fu(dg, 'Dogana dhe TVSH', shuma: true))]),
        const SizedBox(height: 14),
        Container(
          color: blue,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
          child: Row(children: [
            Expanded(child: Text('Totali te më e lira', style: ts(17, w: 650, c: Colors.white))),
            Text(m == null || _tr == null || _dg == null ? '–' : euro(m + _tr! + _dg!), style: titull(38, c: lime)),
          ]),
        ),
        const SizedBox(height: 12),
        Buton(k.status == 'offered' ? 'Përditëso ofertën' : 'Dërgo ofertën', busy: busy, onTap: _oferta),
        if (k.status == 'offered') ...[
          const SizedBox(height: 14),
          Text('Klienti e pranoi me telefon?', style: ts(15, c: mut)),
          Wrap(children: [
            for (final (n, o) in k.offers.indexed)
              Link('${'ABCDE'[n]}, ${euro(k.total(n))}', onTap: busy ? null : () async {
                if (await pyet(context, 'U pranua?', 'Oferta ${'ABCDE'[n]} me total ${euro(k.total(n))}. Pastaj çmimi nuk ndryshohet më.', 'Po, u pranua')) {
                  await _bej(() => klienti.depo.pranoNgaEkipi(k.nr, n), 'Oferta u shënua si e pranuar. ${o.city}'.trim());
                }
              }),
          ]),
        ],
        if (k.status == 'new') Center(child: Link('Shëno që po e kërkojmë', onTap: busy ? null : () => _bej(() => klienti.depo.gjendja(k.nr, 'searching'), 'Klienti e sheh që po e kërkoni.'))),
      ] else ...[
        if (k.offers.isNotEmpty) _rr('Totali', '${euro(k.total())}${k.chosen != null && k.offers[k.chosen!].supplier.isNotEmpty ? ', ${k.offers[k.chosen!].supplier}' : ''}'),
        if (hapat.contains(k.status)) Ndjekja(k),
        if (k.neRruge || k.status == 'accepted')
          Material(
            color: off,
            child: InkWell(
              onTap: busy ? null : _data,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                child: Row(children: [
                  const Icon(Icons.event_outlined, color: blue),
                  const SizedBox(width: 12),
                  Expanded(child: Text(k.arrin.isEmpty ? 'Vendos kur pritet malli' : 'Pritet rreth ${dita(k.arrin)}', style: ts(16, w: 700))),
                  if (k.dite != null) Text(k.dite == 1 ? '1 ditë' : '${k.dite} ditë', style: ts(18, w: 900, ls: -.02)),
                ]),
              ),
            ),
          ),
        if (k.status == 'delivered') ...[
          const SizedBox(height: 10),
          if (k.fatura == null) Buton('Bëje faturën', busy: busy, icon: Icons.receipt_long_outlined, onTap: _fatura) else FaturaKarta(k.fatura!, bg: off, onTap: () => _hapFaturen(k)),
        ],
        if (tjetri != null) ...[
          const SizedBox(height: 10),
          Buton('Vendos: ${emri(tjetri)}', busy: busy, icon: Icons.arrow_forward_sharp, onTap: () => _bej(() => klienti.depo.gjendja(k.nr, tjetri), 'Klienti e sheh hapin e ri.')),
          const SizedBox(height: 10),
          Buton(k.depotPhoto == null ? 'Shto foto nga depoja' : 'Ndërro foton nga depoja', h: 48, bg: off, icon: Icons.add_a_photo_outlined, onTap: busy ? null : _foto),
        ],
      ],
      if (k.status != 'delivered' && k.status != 'cancelled') Center(child: Link('Anulo kërkesën', c: ink, onTap: busy ? null : _anulo))
      else
        Center(child: Link('Fshije kërkesën', c: ink, onTap: busy ? null : _fshi)),
    ]);
  }
}

class _R {
  _R([int c = 0, String q = '', String e = ''])
      : cmimi = TextEditingController(text: c == 0 ? '' : euro(c).replaceAll(' €', '')),
        qyteti = TextEditingController(text: q),
        emri = TextEditingController(text: e);
  final TextEditingController cmimi, qyteti, emri;
  void dispose() {
    cmimi.dispose();
    qyteti.dispose();
    emri.dispose();
  }
}
