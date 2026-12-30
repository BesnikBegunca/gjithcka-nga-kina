import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'klienti.dart';
import 'store.dart';
import 'theme.dart';

// ---------- produktet ----------
class Produktet extends StatefulWidget {
  const Produktet({super.key});
  @override
  State<Produktet> createState() => _ProduktetState();
}

class _ProduktetState extends State<Produktet> {
  List<Artikull>? l;
  Object? gabim;

  @override
  void initState() {
    super.initState();
    _merr();
  }

  Future<void> _merr() async {
    try {
      final x = await klienti.depo.produktet();
      if (mounted) {
        setState(() {
          l = x;
          gabim = null;
        });
      }
    } on Gabim catch (e) {
      if (mounted) setState(() => gabim = e);
    }
  }

  Future<void> _hap([Artikull? a]) async {
    if (await showDialog<bool>(context: context, builder: (_) => _Forma(a)) != true) return;
    await _merr();
    await klienti.rifreskoDyqanin();
  }

  @override
  Widget build(BuildContext context) {
    final p = l;
    if (p == null) return Center(child: gabim == null ? const CircularProgressIndicator(color: blue) : Text('$gabim', style: ts(17)));
    return CustomScrollView(slivers: [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Wrap(spacing: 18, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
            SizedBox(width: 200, child: Buton('Shto produkt', h: 50, icon: Icons.add_sharp, onTap: _hap)),
            Text('Çka publikon këtu del te "Gati për porosi" sapo klienti e hap aplikacionin.', style: ts(16, c: mut)),
          ]),
        ),
      ),
      SliverGrid.builder(
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 270, mainAxisExtent: 290, crossAxisSpacing: 12, mainAxisSpacing: 12),
        itemCount: p.length,
        itemBuilder: (_, i) => Material(
          color: Colors.white,
          child: InkWell(
            onTap: () => _hap(p[i]),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: Opacity(opacity: p[i].aktiv ? 1 : .4, child: Container(color: Colors.white, child: Foto(p[i].foto)))),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p[i].emri, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(17.5, w: 750, ls: -.01)),
                  const SizedBox(height: 2),
                  Row(children: [
                    Expanded(child: Text(p[i].cmimi == null ? 'Me ofertë' : euro(p[i].cmimi!), style: ts(20, w: 900, ls: -.02))),
                    if (!p[i].aktiv) Container(color: hair, padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4), child: Text('I fshehur', style: ts(14, w: 700))),
                  ]),
                ]),
              ),
            ]),
          ),
        ),
      ),
      const SliverToBoxAdapter(child: SizedBox(height: 28)),
    ]);
  }
}

class _Forma extends StatefulWidget {
  const _Forma(this.a);
  final Artikull? a;
  @override
  State<_Forma> createState() => _FormaState();
}

class _FormaState extends State<_Forma> {
  late final a = widget.a;
  late final emri = TextEditingController(text: a?.emri), shenim = TextEditingController(text: a?.shenim);
  late final cmimi = TextEditingController(text: a?.cmimi == null ? '' : euro(a!.cmimi!).replaceAll(' €', ''));
  late bool aktiv = a?.aktiv ?? true;
  Uint8List? foto;
  bool busy = false;
  String? gabim;

  @override
  void dispose() {
    emri.dispose();
    shenim.dispose();
    cmimi.dispose();
    super.dispose();
  }

  Future<void> _bej(Future<void> Function() f) async {
    setState(() {
      busy = true;
      gabim = null;
    });
    try {
      await f();
      if (mounted) Navigator.pop(context, true);
    } on Gabim catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          gabim = '$e';
        });
      }
    }
  }

  Future<void> _ruaj() async {
    final t = cmimi.text.trim(), c = t.isEmpty ? null : cent(t);
    final g = emri.text.trim().length < 2
        ? 'Shkruaj emrin e produktit.'
        : t.isNotEmpty && (c == null || c == 0)
            ? 'Shkruaj çmimin si 2.900 ose 118,50. Lëre bosh kur jepet me ofertë.'
            : a == null && foto == null
                ? 'Shto një foto të produktit.'
                : null;
    if (g != null) return setState(() => gabim = g);
    await _bej(() async => klienti.depo.ruajProduktin(Artikull(a?.id ?? '', emri.text.trim(), a?.foto ?? '', c, shenim: shenim.text.trim(), aktiv: aktiv), foto: foto));
  }

  Future<void> _fshi() async {
    if (await pyet(context, 'Ta fshijmë?', '"${a!.emri}" hiqet nga aplikacioni. Porositë që janë bërë mbeten.', 'Fshije')) await _bej(() => klienti.depo.fshiProduktin(a!.id));
  }

  @override
  Widget build(BuildContext context) {
    Widget f(TextEditingController c, String l, {String? hint, String? suffix}) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(controller: c, enabled: !busy, style: ts(17, w: 650), decoration: InputDecoration(labelText: l, hintText: hint, suffixText: suffix, fillColor: off)),
        );
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Text(a == null ? 'Produkt i ri' : 'Ndrysho produktin', style: titull(32)),
            const SizedBox(height: 18),
            SizedBox(
              height: 210,
              child: Material(
                color: off,
                child: InkWell(
                  onTap: busy
                      ? null
                      : () async {
                          final x = await zgjidhFoto(context, ImageSource.gallery);
                          if (x != null && mounted) setState(() => foto = x);
                        },
                  child: foto != null
                      ? Image.memory(foto!, fit: BoxFit.contain, semanticLabel: 'Fotoja e produktit')
                      : a != null
                          ? Foto(a!.foto, fit: BoxFit.contain)
                          : FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Column(children: [const Icon(Icons.add_a_photo_outlined, size: 40, color: blue), const SizedBox(height: 8), Text('Zgjidh foton', style: ts(18, w: 750))]),
                            ),
                ),
              ),
            ),
            if (a != null || foto != null) Align(alignment: Alignment.centerLeft, child: Text('Shtyp foton për ta ndërruar.', style: ts(15, c: mut))),
            const SizedBox(height: 14),
            f(emri, 'Emri'),
            f(cmimi, 'Çmimi (bosh = me ofertë)', suffix: '€'),
            f(shenim, 'Shënim', hint: 'p.sh. Me doganë të paguar'),
            Segment(const ['I publikuar', 'I fshehur'], at: aktiv ? 0 : 1, onChanged: (i) => setState(() => aktiv = i == 0)),
            const SizedBox(height: 16),
            if (gabim != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(gabim!, style: ts(16, w: 650, c: const Color(0xFFB3261E)))),
            Buton(a == null && aktiv ? 'Publiko produktin' : 'Ruaj', busy: busy, onTap: _ruaj),
            Row(children: [
              if (a != null) Link('Fshije', c: ink, onTap: busy ? null : _fshi),
              const Spacer(),
              Link('Mbylle', onTap: busy ? null : () => Navigator.pop(context)),
            ]),
          ]),
        ),
      ),
    );
  }
}

// ---------- klientët ----------
/// S'ka llogari: një klient është një telefon, me emrin dhe numrin e porosisë së fundit.
class Klientet extends StatefulWidget {
  const Klientet(this.krejt, {super.key, required this.onHap});
  final List<Kerkesa> krejt;
  final ValueChanged<Kerkesa> onHap;
  @override
  State<Klientet> createState() => _KlientetState();
}

int _porositur(List<Kerkesa> l) => l.where((k) => k.chosen != null && k.status != 'cancelled').fold(0, (a, k) => a + k.total());

class _KlientetState extends State<Klientet> {
  String q = '';

  @override
  Widget build(BuildContext context) {
    final g = <String, List<Kerkesa>>{};
    for (final k in widget.krejt) {
      (g[k.celesiKlientit] ??= []).add(k); // Lista vjen nga më e reja, prandaj first ka të dhënat e fundit.
    }
    final l = g.values.where((x) => x.any((k) => '${k.name} ${k.phone} ${k.city} ${k.pajisja} ${k.kodi}'.toLowerCase().contains(q))).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(
        onChanged: (v) => setState(() => q = v.trim().toLowerCase()),
        style: ts(16, w: 600),
        decoration: const InputDecoration(hintText: 'Emri, telefoni, pajisja ose kodi', prefixIcon: Icon(Icons.search_sharp), isDense: true),
      ),
      const SizedBox(height: 14),
      Expanded(
        child: l.isEmpty
            ? Align(alignment: Alignment.topLeft, child: Text(g.isEmpty ? 'Klientët dalin këtu kur e dërgojnë kërkesën e parë.' : "S'u gjet asnjë klient.", style: ts(17, c: mut)))
            : ListView.builder(
                itemCount: l.length,
                itemBuilder: (_, i) {
                  final x = l[i], k = x.first;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: Colors.white,
                      child: InkWell(
                        onTap: () async {
                          final h = await showDialog<Kerkesa>(context: context, builder: (_) => _Historia(x));
                          if (h != null) widget.onHap(h);
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(children: [
                            Icon(k.klienti.isEmpty ? Icons.person_outline_sharp : Icons.smartphone_sharp, color: blue),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(k.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(18, w: 750, ls: -.01)),
                                Text('${k.phone}, ${k.city}', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(15, c: mut)),
                                Text(k.pajisja.isEmpty ? 'Shtuar nga ekipi' : k.pajisja, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(15, c: mut)),
                              ]),
                            ),
                            const SizedBox(width: 12),
                            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                              Text(euro(_porositur(x)), style: ts(20, w: 900, ls: -.02)),
                              Text(x.length == 1 ? '1 kërkesë' : '${x.length} kërkesa', style: ts(15, c: mut)),
                            ]),
                          ]),
                        ),
                      ),
                    ),
                  );
                },
              ),
      ),
    ]);
  }
}

/// Të dhënat e një klienti dhe krejt porositë e tij.
class _Historia extends StatelessWidget {
  const _Historia(this.l);
  final List<Kerkesa> l;

  @override
  Widget build(BuildContext context) {
    final k = l.first;
    Widget r(String a, String b) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [SizedBox(width: 104, child: Text(a, style: ts(16, c: mut))), Expanded(child: SelectableText(b, style: ts(16, w: 650)))]),
        );
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600, maxHeight: 760),
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(24), children: [
          Text(k.name, style: titull(34)),
          const SizedBox(height: 14),
          r('Telefoni', k.phone),
          r('Qyteti', k.city),
          r('Pajisja', k.pajisja.isEmpty ? 'Shtuar nga ekipi' : k.pajisja),
          r('Klient nga', dita(l.last.dates['new'])),
          r('Porositur', euro(_porositur(l))),
          const SizedBox(height: 18),
          Text('Porositë', style: ts(22, w: 850, ls: -.02)),
          const SizedBox(height: 10),
          for (final x in l)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: off,
                child: InkWell(
                  onTap: () => Navigator.pop(context, x),
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Row(children: [
                      Container(width: 58, height: 58, color: Colors.white, child: Foto(x.photo)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(x.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(17, w: 750)),
                          Text('${x.kodi}, ${dita(x.dates['new'])}', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(14.5, c: mut)),
                          const SizedBox(height: 5),
                          Gjendja(x.status),
                        ]),
                      ),
                      if (x.offers.isNotEmpty) Text(euro(x.total()), style: ts(18, w: 900, ls: -.02)),
                    ]),
                  ),
                ),
              ),
            ),
          Align(alignment: Alignment.centerRight, child: Link('Mbylle', onTap: () => Navigator.pop(context))),
        ]),
      ),
    );
  }
}

// ---------- cilësimet ----------
class Cilesimet extends StatefulWidget {
  const Cilesimet({super.key, required this.onDil});
  final VoidCallback onDil;
  @override
  State<Cilesimet> createState() => _CilesimetState();
}

class _CilesimetState extends State<Cilesimet> {
  final tel = TextEditingController(text: numri(klienti.dyqani.telefoni)), insta = TextEditingController(text: klienti.dyqani.instagram);
  final v = TextEditingController(), r1 = TextEditingController(), r2 = TextEditingController();
  final bEmri = TextEditingController(), bNui = TextEditingController(), bAdresa = TextEditingController(), bLlogaria = TextEditingController();
  bool shihet = false, busy = false;

  @override
  void initState() {
    super.initState();
    klienti.depo.biznesi().then((b) {
      if (!mounted) return;
      bEmri.text = b.emri;
      bNui.text = b.nui;
      bAdresa.text = b.adresa;
      bLlogaria.text = b.llogaria;
    }, onError: (Object e) {
      if (mounted) njofto(context, e);
    });
    klienti.rifreskoDyqanin().then((_) {
      if (!mounted) return;
      tel.text = numri(klienti.dyqani.telefoni);
      insta.text = klienti.dyqani.instagram;
    });
  }

  @override
  void dispose() {
    for (final c in [tel, insta, v, r1, r2, bEmri, bNui, bAdresa, bLlogaria]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _bej(Future<void> Function() f, String msg) async {
    setState(() => busy = true);
    try {
      await f();
      if (mounted) njofto(context, msg);
    } on Gabim catch (e) {
      if (mounted) njofto(context, e);
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _kontakti() async {
    final t = tel.text.replaceAll(' ', ''), i = insta.text.trim().replaceFirst('@', '');
    if (!RegExp(r'^\+?\d{6,20}$').hasMatch(t)) return njofto(context, 'Shkruaj numrin si +383 46 998 000.');
    if (!RegExp(r'^[A-Za-z0-9._]{1,30}$').hasMatch(i)) return njofto(context, 'Shkruaj vetëm emrin e Instagramit, pa link.');
    await _bej(() async {
      await klienti.depo.ruajKontaktin(t, i);
      await klienti.rifreskoDyqanin();
    }, 'Kontakti u ruajt. Klientët e shohin menjëherë.');
  }

  Future<void> _biznesi() async {
    final nui = bNui.text.replaceAll(' ', '');
    if (bEmri.text.trim().length < 2) return njofto(context, 'Shkruaj emrin e biznesit.');
    if (!RegExp(r'^\d{0,15}$').hasMatch(nui)) return njofto(context, 'NUI ka vetëm numra.');
    await _bej(() => klienti.depo.ruajBiznesin(Biznesi(emri: bEmri.text.trim(), nui: nui, adresa: bAdresa.text.trim(), llogaria: bLlogaria.text.trim())), 'Të dhënat u ruajtën. Dalin te faturat e reja.');
  }

  Future<void> _fjalekalimi() async {
    if (r1.text.length < 10) return njofto(context, 'Fjalëkalimi i ri duhet së paku 10 shenja.');
    if (r1.text != r2.text) return njofto(context, 'Fjalëkalimi i ri nuk përputhet në të dy fushat.');
    await _bej(() async {
      await klienti.depo.ndrroFjalekalimin(v.text, r1.text);
      for (final c in [v, r1, r2]) {
        c.clear();
      }
    }, 'Fjalëkalimi u ndërrua. Pajisjet e tjera duhet të hyjnë prapë.');
  }

  Widget _kuti(String t, List<Widget> l) => Container(
        color: Colors.white,
        padding: const EdgeInsets.all(22),
        margin: const EdgeInsets.only(bottom: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Text(t, style: ts(22, w: 850, ls: -.02)), const SizedBox(height: 14), ...l]),
      );

  Widget _f(TextEditingController c, String l, {bool fsheh = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          enabled: !busy,
          obscureText: fsheh && !shihet,
          enableSuggestions: !fsheh,
          autocorrect: !fsheh,
          style: ts(17, w: 650),
          decoration: InputDecoration(labelText: l, fillColor: off),
        ),
      );

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: ListView(children: [
            _kuti('Kontakti në aplikacion', [_f(tel, 'Telefoni dhe WhatsApp'), _f(insta, 'Instagrami'), Buton('Ruaj kontaktin', h: 52, icon: null, busy: busy, onTap: _kontakti)]),
            _kuti('Të dhënat në faturë', [
              _f(bEmri, 'Emri i biznesit'),
              _f(bNui, 'NUI'),
              _f(bAdresa, 'Adresa'),
              _f(bLlogaria, 'Llogaria bankare (nëse do të dalë)'),
              Buton('Ruaj të dhënat', h: 52, icon: null, busy: busy, onTap: _biznesi),
            ]),
            _kuti('Fjalëkalimi i ekipit', [
              if (klienti.depo.prove && videoFoto == null)
                Text("Versioni prove s'ka fjalëkalim.", style: ts(17))
              else ...[
                _f(v, 'Fjalëkalimi i tashëm', fsheh: true),
                _f(r1, 'Fjalëkalimi i ri, së paku 10 shenja', fsheh: true),
                _f(r2, 'Shkruaje prapë të riun', fsheh: true),
                Align(alignment: Alignment.centerLeft, child: Link(shihet ? 'Fshihi shkronjat' : 'Shfaqi shkronjat', onTap: () => setState(() => shihet = !shihet))),
                const SizedBox(height: 8),
                Buton('Ndërro fjalëkalimin', h: 52, icon: null, busy: busy, onTap: _fjalekalimi),
              ],
            ]),
            _kuti('Kjo pajisje', [Buton('Dil nga paneli', h: 52, bg: off, icon: Icons.logout_sharp, onTap: widget.onDil)]),
          ]),
        ),
      );
}
