import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import 'animacione.dart';
import 'njoftimet.dart';
import 'paneli.dart';
import 'fatura.dart';
import 'store.dart';
import 'theme.dart';

Future<Uint8List?> zgjidhFoto(BuildContext context, ImageSource s) async {
  try {
    final x = await ImagePicker().pickImage(source: s, maxWidth: 1400, maxHeight: 1400, imageQuality: 82, requestFullMetadata: false);
    if (x == null) return null;
    final b = await x.readAsBytes();
    // Kompjuteri e jep foton siç është, prandaj e zvogëlojmë vetë.
    final f = desktop || !(b[0] == 0xFF && b[1] == 0xD8) ? await compute(zvogelo, b) : b;
    if (f == null && context.mounted) njofto(context, 'Kjo foto nuk lexohet. Provo JPG, PNG ose WebP.');
    return f;
  } on Exception {
    if (context.mounted) njofto(context, s == ImageSource.camera ? 'Kamera nuk u hap. Lejo qasjen te Cilësimet.' : 'Fotoja nuk u hap. Lejo qasjen te Cilësimet.');
    return null;
  }
}

/// JPG me anën e gjatë deri 1400 pikë; null kur skedari s'është foto.
Uint8List? zvogelo(Uint8List b) {
  try {
    var i = img.decodeImage(b);
    if (i == null) return null;
    i = img.bakeOrientation(i);
    if (max(i.width, i.height) > 1400) i = i.width >= i.height ? img.copyResize(i, width: 1400, interpolation: img.Interpolation.average) : img.copyResize(i, height: 1400, interpolation: img.Interpolation.average);
    if (i.hasAlpha) i = img.compositeImage(img.Image(width: i.width, height: i.height)..clear(img.ColorRgb8(255, 255, 255)), i);
    return img.encodeJpg(i, quality: 85);
  } on Exception {
    return null;
  }
}

bool get desktop => const {TargetPlatform.macOS, TargetPlatform.windows, TargetPlatform.linux}.contains(defaultTargetPlatform);

Future<void> hapLink(BuildContext context, String u) async {
  var ok = false;
  try {
    ok = await launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication);
  } on Exception {
    ok = false;
  }
  if (!ok && context.mounted) njofto(context, u.startsWith('tel:') ? 'Na telefono: ${numri(klienti.dyqani.telefoni)}' : 'Linku nuk u hap.');
}

/// "+383 46 998 000", "0038346…" ose "046 998 000" → "38346998000", siç e do WhatsApp-i.
String numriWhatsApp(String t) {
  final d = t.replaceAll(RegExp(r'\D'), '');
  if (d.startsWith('00')) return d.substring(2);
  return d.startsWith('0') ? '383${d.substring(1)}' : d;
}

/// E hap bisedën drejt në aplikacionin WhatsApp; kur s'është i instaluar, hapet faqja wa.me.
Future<void> hapWhatsApp(BuildContext context, [String teksti = 'Përshëndetje, po ju shkruaj nga aplikacioni.']) async {
  final nr = numriWhatsApp(klienti.dyqani.telefoni), t = Uri.encodeComponent(teksti);
  try {
    if (await launchUrl(Uri.parse('whatsapp://send?phone=$nr&text=$t'), mode: LaunchMode.externalApplication)) return;
  } on Exception {
    // Provohet faqja më poshtë.
  }
  if (context.mounted) await hapLink(context, 'https://wa.me/$nr?text=$t');
}

void shko(BuildContext context, Widget w) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => w));

// ---------- kreu me skedat ----------
class Kreu extends StatefulWidget {
  const Kreu({super.key});
  @override
  State<Kreu> createState() => _KreuState();
}

class _KreuState extends State<Kreu> with WidgetsBindingObserver {
  int at = 0;
  Timer? timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    klienti.rifresko();
    klienti.rifreskoDyqanin();
    if (!klienti.depo.prove) timer = Timer.periodic(const Duration(seconds: 30), (_) => klienti.rifresko());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s != AppLifecycleState.resumed) return;
    klienti.rifresko();
    klienti.rifreskoDyqanin();
    Njoftimet.i.kontrollo();
  }

  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _reja() async {
    final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const KerkesaRe()));
    if (ok == true && mounted) setState(() => at = 1);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: klienti,
        builder: (context, _) => Scaffold(
          body: SafeArea(
            bottom: false,
            child: IndexedStack(index: at, children: [
              Ballina(onPorosit: () => setState(() => at = 1)),
              const Porosite(),
              const Une(),
            ]),
          ),
          bottomNavigationBar: Container(
            decoration: const BoxDecoration(color: off, border: Border(top: BorderSide(width: 2))),
            child: SafeArea(
              top: false,
              child: SizedBox(
                height: 66,
                child: Row(children: [
                  _tab(0, Icons.home_sharp, 'Ballina'),
                  _tab(1, Icons.inventory_2_outlined, 'Porositë', badge: klienti.presin),
                  Expanded(
                    child: Center(
                      child: Material(
                        color: lime,
                        child: InkWell(
                          onTap: _reja,
                          child: const Tooltip(message: 'Kërkesë e re', child: SizedBox(width: 60, height: 48, child: Icon(Icons.add_sharp, size: 30))),
                        ),
                      ),
                    ),
                  ),
                  _tab(-1, Icons.chat_outlined, 'WhatsApp', onTap: () => hapWhatsApp(context)),
                  _tab(2, Icons.person_outline_sharp, 'Unë'),
                ]),
              ),
            ),
          ),
        ),
      );

  Widget _tab(int i, IconData ic, String t, {int badge = 0, VoidCallback? onTap}) => Expanded(
        child: Semantics(
          selected: at == i,
          button: true,
          child: InkWell(
            onTap: onTap ?? () => setState(() => at = i),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Badge(isLabelVisible: badge > 0, label: Text('$badge'), backgroundColor: blue, child: Icon(ic, size: 26, color: at == i ? blue : mut)),
              const SizedBox(height: 3),
              Text(t, maxLines: 1, softWrap: false, textScaler: TextScaler.noScaling, style: ts(13, w: 650, c: at == i ? blue : mut, h: 1.1)),
            ]),
          ),
        ),
      );
}

// ---------- ballina ----------
class Ballina extends StatelessWidget {
  const Ballina({super.key, required this.onPorosit});
  final VoidCallback onPorosit;

  Future<void> _hap(BuildContext context, {ImageSource? s, bool link = false}) async {
    final f = s == null ? null : await zgjidhFoto(context, s);
    if (!context.mounted || (s != null && f == null)) return;
    final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => KerkesaRe(foto: f, meLink: link)));
    if (ok == true) onPorosit();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: klienti, builder: (context, _) => _faqja(context));

  Widget _faqja(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width, produktet = klienti.dyqani.produktet;
    return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      const Padding(padding: EdgeInsets.fromLTRB(16, 12, 16, 14), child: Align(alignment: Alignment.centerLeft, child: Logo())),
      Container(
        margin: const EdgeInsets.symmetric(horizontal: 14),
        color: blue,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            height: (w * .92).clamp(320, 440),
            child: Stack(children: [
              Positioned(right: -6, bottom: 8, width: (w * .68).clamp(240, 380), child: const Foto('assets/foto/kolltuk.png')),
              Positioned(
                left: 16, top: 16, //
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('E pe diku?', textScaler: TextScaler.noScaling, style: titull(w < 380 ? 44 : 52, c: Colors.white)),
                  Text('Ta gjejmë.', textScaler: TextScaler.noScaling, style: titull(w < 380 ? 44 : 52, c: lime)),
                ]),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Expanded(flex: 10, child: _shkurt(Icons.photo_camera_outlined, 'Foto', () => _hap(context, s: ImageSource.camera))),
              const SizedBox(width: 8),
              Expanded(flex: 11, child: _shkurt(Icons.image_outlined, 'Galeria', () => _hap(context, s: ImageSource.gallery))),
              const SizedBox(width: 8),
              Expanded(flex: 9, child: _shkurt(Icons.link_sharp, 'Link', () => _hap(context, link: true))),
            ]),
          ),
        ]),
      ),
      if (produktet.isNotEmpty) Padding(
        padding: const EdgeInsets.fromLTRB(16, 26, 16, 12),
        child: Text('Gati për porosi', style: ts(24, w: 850, ls: -.02)),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: LayoutBuilder(builder: (context, b) {
          final gj = b.maxWidth, gjysma = (gj - 10) / 2;
          return Wrap(spacing: 10, runSpacing: 10, children: [
            for (final (i, a) in produktet.indexed)
              SizedBox(
                width: i == 0 || i == produktet.length - 1 && i.isOdd ? gj : gjysma,
                height: i == 0 || i == produktet.length - 1 && i.isOdd ? gj * .62 : gjysma * 1.18,
                child: _Karta(a, i, onTap: () async {
                  final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => KerkesaRe(artikull: a)));
                  if (ok == true) onPorosit();
                }),
              ),
          ]);
        }),
      ),
    ]);
  }

  Widget _shkurt(IconData i, String t, VoidCallback f) => Material(
        color: lime,
        child: InkWell(
          onTap: f,
          child: SizedBox(
            height: 50,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(children: [Icon(i, size: 22), const SizedBox(width: 6), Text(t, style: ts(16, w: 700))]),
              ),
            ),
          ),
        ),
      );
}

class _Karta extends StatelessWidget {
  const _Karta(this.a, this.i, {required this.onTap});
  final Artikull a;
  final int i;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    // Sfondi i secilës foto te postimi i tyre.
    final bg = switch (a.foto) {
      'assets/foto/dent.jpg' => const Color(0xFFF7F7F4),
      'assets/foto/tread.jpg' => lime,
      final f when f.startsWith('assets/') => blue,
      _ => Colors.white,
    };
    final fg = bg == blue ? Colors.white : ink;
    return Semantics(
      button: true,
      child: Material(
        color: bg,
        child: InkWell(
          onTap: onTap,
          child: Stack(children: [
            Positioned.fill(top: 38, bottom: 6, child: Foto(a.foto, fit: a.foto.startsWith('assets/') ? BoxFit.contain : BoxFit.cover)),
            Positioned(left: 12, top: 10, right: 8, child: Text(a.emri, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(16, w: 750, c: fg))),
            Positioned(
              right: 0, bottom: 0, //
              child: Container(
                color: bg == lime ? ink : lime,
                padding: const EdgeInsets.fromLTRB(12, 5, 12, 6),
                child: Text(a.cmimi == null ? 'Kërko ofertë' : euro(a.cmimi!), style: ts(a.cmimi == null ? 16 : 22, w: 900, c: bg == lime ? Colors.white : ink, h: 1.15, ls: -.02)),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

// ---------- kërkesa e re ----------
class KerkesaRe extends StatefulWidget {
  const KerkesaRe({super.key, this.foto, this.artikull, this.meLink = false, this.ekipi = false});
  final Uint8List? foto;
  final Artikull? artikull;
  final bool meLink;

  /// Kur ekipi e shton kërkesën për një klient që shkroi në DM ose telefonoi.
  final bool ekipi;
  @override
  State<KerkesaRe> createState() => _KerkesaReState();
}

class _KerkesaReState extends State<KerkesaRe> {
  final form = GlobalKey<FormState>();
  late Uint8List? foto = widget.foto;
  late final c = {
    'title': TextEditingController(text: widget.artikull?.emri),
    'qty': TextEditingController(text: '1'),
    for (final k in ['link', 'note']) k: TextEditingController(),
    for (final k in ['name', 'mbiemri', 'phone', 'city']) k: TextEditingController(text: widget.ekipi ? '' : _ruajtur(k)),
  };
  /// Versionet e para e ruanin emrin e plotë në një fushë.
  static String? _ruajtur(String k) {
    final p = klienti.prefs, emri = p.getString('k_name') ?? '', i = emri.indexOf(' ');
    if (p.getString('k_mbiemri') == null && i > 0) {
      if (k == 'name') return emri.substring(0, i);
      if (k == 'mbiemri') return emri.substring(i + 1);
    }
    return p.getString('k_$k');
  }

  late bool biz = !widget.ekipi && (klienti.prefs.getBool('k_biz') ?? false);
  bool kontejner = false, busy = false;

  @override
  void dispose() {
    for (final x in c.values) {
      x.dispose();
    }
    super.dispose();
  }

  Future<void> _foto() async {
    final s = desktop ? ImageSource.gallery : await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: off,
      shape: const RoundedRectangleBorder(),
      builder: (x) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Buton('Bëj foto', icon: Icons.photo_camera_outlined, onTap: () => Navigator.pop(x, ImageSource.camera)),
            const SizedBox(height: 10),
            Buton('Zgjidh nga galeria', icon: Icons.image_outlined, bg: Colors.white, onTap: () => Navigator.pop(x, ImageSource.gallery)),
          ]),
        ),
      ),
    );
    if (s == null || !mounted) return;
    final f = await zgjidhFoto(context, s);
    if (f != null && mounted) setState(() => foto = f);
  }

  Future<void> _dergo() async {
    if (!form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => busy = true);
    final v = {for (final e in c.entries) e.key: e.value.text.trim()};
    final k = {...v, 'name': '${v['name']} ${v['mbiemri']}'.trim(), 'emri': v['name'], 'qty': int.parse(v['qty']!), 'biz': biz, 'container': kontejner, 'catalog': widget.artikull?.id ?? ''};
    try {
      if (widget.ekipi) {
        final n = await klienti.depo.krijoNgaEkipi(k, foto);
        if (mounted) Navigator.pop(context, n);
        return;
      }
      for (final k in ['name', 'mbiemri', 'phone', 'city']) {
        await klienti.prefs.setString('k_$k', v[k]!);
      }
      await klienti.prefs.setBool('k_biz', biz);
      final nr = await klienti.dergo(k, foto);
      if (!mounted) return;
      unawaited(HapticFeedback.mediumImpact());
      setState(() => busy = false); // Rrotulluesi mos të punojë pas dritares.
      final kodi = klienti.miat.where((x) => x.nr == nr).firstOrNull?.kodi ?? '';
      await showDialog<void>(context: context, builder: (_) => UDergua(kodi.isEmpty ? 'Nr. $nr' : kodi));
      if (!mounted) return;
      Navigator.pop(context, true);
      // Tash ka kuptim me pyet: oferta vjen më vonë, kur aplikacioni është i mbyllur.
      if (Njoftimet.i.gjendja.value == 'papyetur') await Njoftimet.i.lejo();
    } on Gabim catch (e) {
      if (!mounted) return;
      setState(() => busy = false);
      njofto(context, e);
    }
  }

  static const _ikonat = {
    'title': Icons.search_sharp, 'link': Icons.link_sharp, 'qty': Icons.tag_sharp, 'note': Icons.edit_note_sharp, //
    'name': Icons.person_outline_sharp, 'mbiemri': Icons.badge_outlined, 'phone': Icons.call_outlined, 'city': Icons.location_on_outlined,
  };

  Widget _f(String k, String l, {TextInputType? t, String? Function(String)? v, int lines = 1, bool auto = false, String? hint, Iterable<String>? fill}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          key: ValueKey(k),
          controller: c[k],
          autofocus: auto,
          enabled: !busy,
          keyboardType: t,
          minLines: lines,
          maxLines: lines == 1 ? 1 : 5,
          autofillHints: fill,
          textInputAction: lines > 1 ? null : k == 'city' ? TextInputAction.done : TextInputAction.next,
          inputFormatters: k == 'qty' ? [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)] : null,
          style: ts(18, w: 650),
          decoration: InputDecoration(labelText: l, hintText: hint, prefixIcon: Icon(_ikonat[k], color: blue)),
          validator: (x) => v?.call((x ?? '').trim()),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final a = widget.artikull;
    String? minimum(String s, int n) => s.length < n ? 'Plotëso këtë fushë.' : null;
    return Scaffold(
      appBar: AppBar(title: Text(a == null ? 'Kërkesë e re' : 'Porosi')),
      body: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 640), child: Form(
        key: form,
        // Column e jo ListView: çdo fushë duhet të kontrollohet edhe kur s'shihet në ekran.
        child: SingleChildScrollView(keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, padding: const EdgeInsets.fromLTRB(14, 2, 14, 24), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            height: 220,
            child: Material(
              color: Colors.white,
              child: InkWell(
                onTap: busy ? null : _foto,
                child: foto != null
                    ? Image.memory(foto!, fit: BoxFit.contain, semanticLabel: 'Fotoja e produktit')
                    : a != null
                        ? Padding(padding: const EdgeInsets.all(12), child: Foto(a.foto, fit: BoxFit.contain))
                        : FittedBox(fit: BoxFit.scaleDown, child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                            const Icon(Icons.add_a_photo_outlined, size: 44, color: blue),
                            const SizedBox(height: 10),
                            Text('Shto foton e produktit', style: ts(19, w: 750)),
                            Text('E kërkojmë edhe pa link', style: ts(16, c: mut)),
                          ])),
              ),
            ),
          ),
          if (a != null)
            Container(
              color: blue,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: Row(children: [
                Expanded(child: Text(a.shenim.isEmpty ? 'Çmimin e merr me ofertë' : a.shenim, style: ts(17, w: 600, c: Colors.white))),
                if (a.cmimi != null) Text(euro(a.cmimi!), style: titull(32, c: lime)),
              ]),
            ),
          const SizedBox(height: 12),
          _f('title', 'Çka po kërkon?', hint: 'p.sh. kolltuk i kaltër', v: (s) => minimum(s, 2)),
          if (a == null)
            _f('link', 'Linku (nëse e ke)',
                t: TextInputType.url, auto: widget.meLink, hint: 'https://', v: (s) => s.isNotEmpty && !RegExp(r'^https?://\S+\.\S+').hasMatch(s) ? 'Linku duhet të fillojë me https://' : null),
          _f('qty', 'Sa copë?', t: TextInputType.number, v: (s) => (int.tryParse(s) ?? 0) < 1 ? 'Shkruaj sa copë të duhen.' : null),
          Segment(const ['Për shtëpi', 'Për biznes'], ikonat: const [Icons.home_outlined, Icons.storefront_outlined], at: biz ? 1 : 0, onChanged: (i) => setState(() => biz = i == 1)),
          const SizedBox(height: 10),
          Segment(const ['Pako', 'Kontejner'], ikonat: const [Icons.inventory_2_outlined, Icons.directions_boat_outlined], at: kontejner ? 1 : 0, onChanged: (i) => setState(() => kontejner = i == 1)),
          const SizedBox(height: 12),
          _f('note', 'Madhësia, ngjyra ose diçka tjetër', lines: 2),
          const SizedBox(height: 10),
          Text(widget.ekipi ? 'Klienti' : 'Ku të kthejmë përgjigje?', style: ts(21, w: 850, ls: -.02)),
          const SizedBox(height: 10),
          AutofillGroup(
            child: Column(children: [
              _f('name', 'Emri', t: TextInputType.name, fill: const [AutofillHints.givenName], v: (s) => minimum(s, 2)),
              _f('mbiemri', 'Mbiemri', t: TextInputType.name, fill: const [AutofillHints.familyName], v: (s) => widget.ekipi ? null : minimum(s, 2)),
              _f('phone', 'Telefoni', t: TextInputType.phone, fill: const [AutofillHints.telephoneNumber], v: (s) => s.replaceAll(RegExp(r'\D'), '').length < 6 ? 'Shkruaj numrin e telefonit.' : null),
              _f('city', 'Qyteti', fill: const [AutofillHints.addressCity], v: (s) => minimum(s, 2)),
            ]),
          ),
        ])),
      ))),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(14, 10, 14, 14),
        child: Center(heightFactor: 1, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 612), child: Buton(busy ? 'Po dërgohet' : widget.ekipi ? 'Ruaje kërkesën' : 'Dërgo kërkesën', busy: busy, onTap: _dergo))),
      ),
    );
  }
}

// ---------- porositë ----------
class Porosite extends StatelessWidget {
  const Porosite({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: klienti, builder: (context, _) => _lista(context));

  Widget _lista(BuildContext context) {
    final l = klienti.miat;
    return RefreshIndicator(
      color: blue,
      onRefresh: klienti.rifresko,
      child: ListView(keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(14, 18, 14, 24), children: [
        Text('Porositë', style: titull(44)),
        const SizedBox(height: 16),
        const GjurmoMeKod(),
        const SizedBox(height: 16),
        if (klienti.gabim != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text('${klienti.gabim}', style: ts(16, w: 600))),
        if (l.isEmpty)
          Container(
            color: Colors.white,
            padding: const EdgeInsets.all(18),
            child: Text("Ende s'ke dërguar asgjë. Bëj një foto të produktit që e do dhe oferta të vjen këtu.", style: ts(17)),
          ),
        for (final (i, k) in l.indexed)
          Hyrje(
            key: ValueKey(k.nr),
            radha: i,
            child: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
              color: Colors.white,
              child: InkWell(
                onTap: () => shko(context, Porosia(k.nr)),
                child: Row(children: [
                  Container(width: 96, height: 104, color: off, child: Foto(k.photo)),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(k.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(18, w: 750, ls: -.01)),
                      Text('Nr. ${k.nr}, ${k.sasia}', style: ts(15, c: mut)),
                      const SizedBox(height: 7),
                      Gjendja(k.status, klient: true),
                    ]),
                  ),
                  if (k.offers.isNotEmpty) Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: Text(euro(k.total()), style: ts(22, w: 900, ls: -.02))),
                ]),
              ),
            ),
          )),
      ]),
    );
  }
}

// ---------- oferta dhe ndjekja ----------
class Porosia extends StatefulWidget {
  const Porosia(this.nr, {super.key});
  final int nr;
  @override
  State<Porosia> createState() => _PorosiaState();
}

class _PorosiaState extends State<Porosia> {
  int? zgjedhur;
  bool busy = false;

  Future<void> _bej(Future<void> Function() f) async {
    setState(() => busy = true);
    try {
      await f();
    } on Gabim catch (e) {
      if (mounted) njofto(context, e);
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _fshi() async {
    if (!await pyet(context, 'Ta fshijmë?', 'Kërkesa, fotoja dhe të dhënat e tua fshihen dhe nuk kthehen.', 'Fshije')) return;
    await _bej(() async {
      await klienti.fshi(widget.nr);
      if (mounted) Navigator.pop(context);
    });
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: klienti,
        builder: (context, _) {
          final k = klienti.miat.where((x) => x.nr == widget.nr).firstOrNull;
          if (k == null) return Scaffold(appBar: AppBar(), body: Center(child: Text('Kjo kërkesë është fshirë.', style: ts(17))));
          final at = zgjedhur ?? k.chosen ?? k.meELira;
          final ndjekje = hapat.contains(k.status);
          return Scaffold(
            appBar: AppBar(title: Text('${ndjekje ? 'Porosia' : k.status == 'offered' ? 'Oferta' : 'Kërkesa'} ${k.nr}')),
            body: RefreshIndicator(
              color: blue,
              onRefresh: klienti.rifresko,
              child: ListView(padding: const EdgeInsets.fromLTRB(14, 2, 14, 28), children: [
                if (ndjekje) ...[const Etiketa(), Rruga(k), Ndjekja(k), if (k.depotPhoto != null) _depo(k)],
                if (!ndjekje) Container(height: 210, color: Colors.white, padding: const EdgeInsets.all(8), child: Foto(k.photo, fit: BoxFit.contain, label: k.title)),
                const SizedBox(height: 12),
                Text(k.title, style: ts(23, w: 850, ls: -.02, h: 1.15)),
                Text('${k.sasia}, ${k.container ? 'kontejner' : 'pako'}', style: ts(16, c: mut)),
                if (k.kodi.isNotEmpty) KodiPorosise(k.kodi),
                const SizedBox(height: 14),
                if (k.status == 'new' || k.status == 'searching')
                  _kuti(k.status == 'new' ? 'E morëm kërkesën' : 'Po e kërkojmë', 'I krahasojmë çmimet te disa furnitorë në Kinë dhe ta kthejmë ofertën këtu.'),
                if (k.status == 'cancelled') _kuti('Kërkesa u anulua', 'Na telefono nëse e do prapë.'),
                if (k.status == 'accepted') _kuti('E pranove ofertën', 'Të telefonojmë në ${k.phone} për pagesën, pastaj porosia niset.'),
                if (k.offers.isNotEmpty) ...[
                  if (k.status == 'offered' && k.offers.length > 1)
                    for (final (i, o) in k.offers.indexed) Hyrje(radha: i * 2, child: _oferta(k, i, o, i == at)),
                  _totali(k, at),
                ],
                if (k.fatura != null) ...[
                  const SizedBox(height: 8),
                  FaturaKarta(
                    k.fatura!,
                    imja: true,
                    onTap: () => Navigator.push(
                        context, MaterialPageRoute<void>(builder: (_) => FaturaFaqja(k.fatura!, imja: true, merr: (t) => klienti.fatura(k.nr, t), nenshkruaj: (e, v) => klienti.nenshkruaj(k.nr, e, v)))),
                  ),
                ],
                const SizedBox(height: 8),
                Material(
                  color: Colors.white,
                  child: InkWell(
                    onTap: () => hapWhatsApp(context, 'Përshëndetje, po ju shkruaj për ${ndjekje ? 'porosinë' : 'kërkesën'} ${k.nr}, ${k.title}.'),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                      child: Row(children: [
                        const Icon(Icons.chat_outlined, size: 26, color: blue),
                        const SizedBox(width: 12),
                        Expanded(child: Text('Pyet në WhatsApp', style: ts(18, w: 750, ls: -.01))),
                        const Icon(Icons.north_east_sharp, size: 22),
                      ]),
                    ),
                  ),
                ),
                Row(children: [
                  Link('Na telefono', onTap: () => hapLink(context, 'tel:${klienti.dyqani.telefoni}')),
                  const Spacer(),
                  if (!k.neRruge) Link('Fshije', c: ink, onTap: busy ? null : _fshi),
                ]),
              ]),
            ),
            bottomNavigationBar: k.status != 'offered'
                ? null
                : SafeArea(
                    minimum: const EdgeInsets.fromLTRB(14, 10, 14, 14),
                    child: Buton('Prano ofertën', busy: busy, onTap: () => _bej(() => klienti.prano(k.nr, at))),
                  ),
          );
        },
      );

  Widget _kuti(String t, String b) => Container(
        color: blue,
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
        margin: const EdgeInsets.only(bottom: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t, style: titull(32, c: lime)),
          const SizedBox(height: 8),
          Text(b, style: ts(17, c: Colors.white)),
        ]),
      );

  Widget _oferta(Kerkesa k, int i, Oferta o, bool on) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Semantics(
          button: true,
          selected: on,
          child: Material(
            color: on ? blue : Colors.white,
            child: InkWell(
              onTap: () => setState(() => zgjedhur = i),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Row(children: [
                  Icon(on ? Icons.check_box_sharp : Icons.check_box_outline_blank_sharp, color: on ? lime : ink),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Furnitori ${'ABCDE'[i]}', style: ts(19, w: 750, c: on ? Colors.white : ink)),
                      Text([if (i == k.meELira) 'Më e lira', if (o.city.isNotEmpty) '${o.city}, Kinë'].join(', '), style: ts(15, c: on ? Colors.white : mut)),
                    ]),
                  ),
                  Text(euro(o.price), style: ts(34, w: 900, wd: 85, c: on ? lime : ink, h: 1.1, ls: -.03)),
                ]),
              ),
            ),
          ),
        ),
      );

  Widget _totali(Kerkesa k, int at) {
    Widget r(String a, int c) => Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: hair, width: 1.5))),
          child: Row(children: [Expanded(child: Text(a, style: ts(17))), Text(c == 0 ? 'Përfshirë' : euro(c), style: ts(17, w: 750))]),
        );
    return Column(children: [
      Container(
        color: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(children: [r('Produkti', k.offers[at].price), r('Transporti Kinë–Kosovë', k.transport), r('Dogana dhe TVSH', k.customs)]),
      ),
      Container(
        color: blue,
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Totali në Kosovë', style: ts(17, w: 650, c: Colors.white)),
          FittedBox(child: EuroQeRritet(k.total(at), style: titull(80, c: lime))),
        ]),
      ),
    ]);
  }

  Widget _depo(Kerkesa k) => fotoNgaDepoja(k);
}

Widget fotoNgaDepoja(Kerkesa k) => Container(
        color: Colors.white,
        constraints: const BoxConstraints(minHeight: 116),
        child: Row(children: [
          Container(width: 126, height: 116, color: blue, padding: k.depotPhoto!.startsWith('assets/') ? const EdgeInsets.all(8) : EdgeInsets.zero, child: Foto(k.depotPhoto, label: 'Foto nga depoja')),
          const SizedBox(width: 14),
          Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Foto nga depoja', style: ts(18, w: 750)),
            Text('Kështu duket malli yt në Kinë', style: ts(15, c: mut)),
          ])),
        ]),
      );

/// Kodi i porosisë me kopjim. Kush e ka, sheh ku është malli.
class KodiPorosise extends StatelessWidget {
  const KodiPorosise(this.kodi, {super.key, this.bg = Colors.white});
  final String kodi;
  final Color bg;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Material(
          color: bg,
          child: InkWell(
            onTap: () async {
              await Clipboard.setData(ClipboardData(text: kodi));
              if (context.mounted) njofto(context, 'Kodi $kodi u kopjua.');
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Kodi i porosisë', style: ts(14, c: mut)),
                    Text(kodi, style: ts(22, w: 850, h: 1.2, ls: .02)),
                  ]),
                ),
                const Icon(Icons.copy_sharp, color: blue, semanticLabel: 'Kopjo kodin'),
              ]),
            ),
          ),
        ),
      );
}

/// Fusha ku shkruhet kodi; punon edhe për porositë e bëra nga një telefon tjetër.
class GjurmoMeKod extends StatefulWidget {
  const GjurmoMeKod({super.key});
  @override
  State<GjurmoMeKod> createState() => _GjurmoMeKodState();
}

class _GjurmoMeKodState extends State<GjurmoMeKod> {
  final c = TextEditingController();
  bool busy = false;

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  Future<void> _gjej() async {
    if (busy) return;
    if (kodiPaster(c.text).length != 8) return njofto(context, 'Shkruaj kodin si GK-7KP2-A142.');
    FocusScope.of(context).unfocus();
    setState(() => busy = true);
    try {
      final k = await Verifikimi.hap(context, c.text.trim());
      if (mounted) shko(context, Gjurmimi(k));
    } on Gabim catch (e) {
      if (mounted) njofto(context, e);
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => TextField(
        controller: c,
        textCapitalization: TextCapitalization.characters,
        autocorrect: false,
        enableSuggestions: false,
        textInputAction: TextInputAction.search,
        onSubmitted: (_) => _gjej(),
        style: ts(18, w: 750, ls: .02),
        decoration: InputDecoration(
          labelText: 'Ku është porosia? Shkruaj kodin',
          hintText: 'GK-',
          prefixIcon: const Icon(Icons.qr_code_scanner_sharp, color: blue),
          suffixIcon: Padding(
            padding: const EdgeInsets.all(7),
            child: IconButton.filled(
              tooltip: 'Gjeje porosinë',
              onPressed: _gjej,
              style: IconButton.styleFrom(backgroundColor: lime, foregroundColor: ink, minimumSize: const Size(46, 46), shape: const RoundedRectangleBorder()),
              icon: const Icon(Icons.arrow_forward_sharp),
            ),
          ),
        ),
      );
}

/// Çka sheh kushdo me kod: produktin dhe vendin, pa emra dhe pa çmime.
class Gjurmimi extends StatelessWidget {
  const Gjurmimi(this.k, {super.key});
  final Kerkesa k;
  @override
  Widget build(BuildContext context) {
    final rruges = hapat.contains(k.status);
    return Scaffold(
      appBar: AppBar(title: Text('Porosia ${k.nr}')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(padding: const EdgeInsets.fromLTRB(14, 2, 14, 28), children: [
            if (rruges) ...[const Etiketa(), Rruga(k), Ndjekja(k), if (k.depotPhoto != null) fotoNgaDepoja(k)] else ...[
              Container(height: 210, color: Colors.white, padding: const EdgeInsets.all(8), child: Foto(k.photo, fit: BoxFit.contain, label: k.title)),
              Container(
                color: blue,
                padding: const EdgeInsets.all(18),
                child: Row(children: [
                  Container(width: 46, height: 46, color: lime, child: Icon(ikona(k.status), color: ink, size: 28)),
                  const SizedBox(width: 14),
                  Expanded(child: Text(
                    switch (k.status) {
                      'cancelled' => 'Kërkesa u anulua',
                      'accepted' => 'Oferta u pranua, pritet pagesa',
                      'offered' => 'Oferta është gati',
                      _ => 'Po e kërkojmë produktin',
                    },
                    style: titull(28, c: lime))),
                ]),
              ),
            ],
            const SizedBox(height: 14),
            Text(k.title, style: ts(23, w: 850, ls: -.02, h: 1.15)),
            Text('${k.sasia}, ${k.container ? 'kontejner' : 'pako'}', style: ts(16, c: mut)),
            KodiPorosise(k.kodi),
          ]),
        ),
      ),
    );
  }
}

/// Hapat me ikona. Vija mbushet nga lart poshtë dhe hapi i tashëm pulson pak.
class Ndjekja extends StatelessWidget {
  const Ndjekja(this.k, {super.key});
  final Kerkesa k;
  @override
  Widget build(BuildContext context) {
    final at = hapat.indexOf(k.status), n = hapat.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 20, 6, 6),
      child: Rritje(
        koha: const Duration(milliseconds: 1700),
        kurba: Curves.linear,
        builder: (context, v) => Column(children: [
          for (final (i, h) in hapat.indexed) _hapi(i, h, at, n, Curves.easeOutCubic.transform(((v - i * .11) / .35).clamp(0, 1).toDouble()), v),
        ]),
      ),
    );
  }

  Widget _hapi(int i, String h, int at, int n, double hyrja, double v) {
    const m = 42.0;
    // Dy pulsime pasi të ketë dalë lista.
    final puls = i == at && v > .6 && v < 1 ? sin((v - .6) / .4 * pi * 2).abs() : 0.0;
    return Opacity(
      opacity: hyrja,
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            width: m,
            child: Column(children: [
              Container(
                width: m,
                height: m,
                decoration: BoxDecoration(
                  color: i < at ? ink : i == at ? blue : off,
                  border: Border.all(width: 2.5, color: i < at ? ink : i == at ? blue : const Color(0xFF8B8C84)),
                  boxShadow: puls > 0 ? [BoxShadow(color: blue.withValues(alpha: .35 * puls), spreadRadius: 9 * puls)] : null,
                ),
                child: Icon(i < at ? Icons.check_sharp : ikona(h), size: 24, color: i <= at ? lime : mut),
              ),
              if (i < n - 1)
                Expanded(
                  child: Stack(alignment: Alignment.topCenter, children: [
                    Container(width: 4, color: const Color(0xFFC5C6BE)),
                    if (i < at) Positioned.fill(child: Align(alignment: Alignment.topCenter, child: FractionallySizedBox(heightFactor: hyrja, child: Container(width: 4, color: ink)))),
                  ]),
                ),
            ]),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Transform.translate(
              offset: Offset(18 * (1 - hyrja), 0),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 22),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(emri(h), style: ts(i == at ? 22 : 18, w: i == at ? 850 : 700, c: i == at ? blue : i < at ? ink : mut, h: 1.2)),
                  Text(i <= at ? dita(k.dates[h]) : 'Pritet', style: ts(15, c: mut)),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

// ---------- unë ----------
class Une extends StatelessWidget {
  const Une({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: klienti, builder: (context, _) => _faqja(context));

  Widget _faqja(BuildContext context) {
    Widget r(IconData i, String t, VoidCallback f) => Material(
          color: Colors.white,
          child: InkWell(
            onTap: f,
            child: Container(
              constraints: const BoxConstraints(minHeight: 64),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: hair, width: 1.5))),
              child: Row(children: [Icon(i, color: blue), const SizedBox(width: 14), Expanded(child: Text(t, style: ts(18, w: 650))), const Icon(Icons.chevron_right_sharp)]),
            ),
          ),
        );
    return ListView(padding: const EdgeInsets.fromLTRB(14, 18, 14, 24), children: [
      Text('Unë', style: titull(44)),
      const SizedBox(height: 16),
      r(Icons.chat_outlined, 'Shkruaj në WhatsApp', () => hapWhatsApp(context)),
      r(Icons.call_outlined, numri(klienti.dyqani.telefoni), () => hapLink(context, 'tel:${klienti.dyqani.telefoni}')),
      r(Icons.alternate_email_sharp, '${klienti.dyqani.instagram} në Instagram', () => hapLink(context, 'https://www.instagram.com/${klienti.dyqani.instagram}/')),
      if (!klienti.depo.prove) r(Icons.lock_outline_sharp, 'Privatësia', () => hapLink(context, '$api/privatesia')),
      ValueListenableBuilder(
        valueListenable: Njoftimet.i.gjendja,
        builder: (context, g, _) => g == null
            ? const SizedBox.shrink()
            : r(g == 'lejuar' ? Icons.notifications_active_outlined : Icons.notifications_none_sharp, g == 'lejuar' ? 'Njoftimet janë të ndezura' : 'Ndizi njoftimet',
                () => g == 'papyetur' ? Njoftimet.i.lejo() : Njoftimet.i.cilesimet()),
      ),
      r(Icons.badge_outlined, 'Hyrja e ekipit', () => shko(context, const Ekipi())),
      const SizedBox(height: 18),
      Text(
          klienti.depo.prove
              ? 'Version prove. Kërkesat ruhen vetëm në këtë pajisje dhe nuk i shkojnë askujt.'
              : 'Pa llogari dhe pa fjalëkalim. Çdo kërkesë mund ta fshish vetë.',
          style: ts(15, c: mut)),
      const SizedBox(height: 6),
      Text('Designed by Besnik Begunca', style: ts(15, c: mut)),
    ]);
  }
}
