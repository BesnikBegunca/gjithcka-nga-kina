import 'dart:typed_data';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import 'animacione.dart';
import 'store.dart';
import 'theme.dart';

/// Hap faturën. Marrësi nënshkruan këtu: në telefonin e vet ose në pajisjen e ekipit.
class FaturaFaqja extends StatefulWidget {
  const FaturaFaqja(this.f, {super.key, required this.merr, required this.nenshkruaj, this.imja = false});
  final Fatura f;

  /// "pdf" ose "png".
  final Future<Uint8List> Function(String lloji) merr;
  final Future<Fatura> Function(String emri, Vijat vijat) nenshkruaj;

  /// E hap vetë klienti.
  final bool imja;
  @override
  State<FaturaFaqja> createState() => _FaturaFaqjaState();
}

class _FaturaFaqjaState extends State<FaturaFaqja> {
  late Fatura f = widget.f;
  Uint8List? foto;
  Object? gabim;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    _foto();
  }

  Future<void> _foto() async {
    try {
      final b = await widget.merr('png');
      if (mounted) {
        setState(() {
          foto = b;
          gabim = null;
        });
      }
    } on Gabim catch (e) {
      if (mounted) setState(() => gabim = e);
    }
  }

  Future<void> _bej(Future<void> Function() g) async {
    setState(() => busy = true);
    try {
      await g();
    } on Gabim catch (e) {
      if (mounted) njofto(context, e);
    } on Exception {
      if (mounted) njofto(context, 'Kjo pajisje nuk e hapi printimin. Provo "Ruaje ose dërgoje".');
    }
    if (mounted) setState(() => busy = false);
  }

  String get _emri => 'Fatura ${f.nr}.pdf';
  Future<void> _printo() => _bej(() async {
        final b = await widget.merr('pdf');
        await Printing.layoutPdf(onLayout: (_) async => b, name: _emri);
      });
  Future<void> _ndaj() => _bej(() async => Printing.sharePdf(bytes: await widget.merr('pdf'), filename: _emri));

  Future<void> _nenshkruaj() async {
    final n = await Nenshkrimi.merr(context, f.klienti);
    if (n == null) return;
    await _bej(() async {
      final e = await widget.nenshkruaj(n.$1, n.$2);
      if (!mounted) return;
      setState(() {
        f = e;
        foto = null;
      });
      await _foto();
      if (mounted) njofto(context, 'Fatura u nënshkrua dhe u vulos.');
    });
  }

  @override
  Widget build(BuildContext context) {
    final gjere = MediaQuery.sizeOf(context).width >= 700;
    final nenshkruhet = !f.nenshkruar;
    final butonat = [
      if (nenshkruhet) Buton(widget.imja ? 'Nënshkruaje faturën' : 'Nënshkruan marrësi', icon: Icons.draw_outlined, onTap: busy ? null : _nenshkruaj),
      Buton('Printo', bg: nenshkruhet ? off : lime, icon: Icons.print_outlined, busy: busy, onTap: _printo),
      Buton('Ruaje ose dërgoje', bg: off, icon: Icons.ios_share_sharp, onTap: busy ? null : _ndaj),
    ];
    final fleta = Container(
      color: hair,
      alignment: Alignment.center,
      child: foto == null
          ? (gabim == null
              ? const CircularProgressIndicator(color: blue)
              : Column(mainAxisSize: MainAxisSize.min, children: [Text('$gabim', textAlign: TextAlign.center, style: ts(17)), Link('Provo përsëri', onTap: _foto)]))
          : InteractiveViewer(
              maxScale: 5,
              child: Padding(
                padding: EdgeInsets.all(gjere ? 26 : 14),
                child: Center(
                  child: Rritje(
                    koha: const Duration(milliseconds: 520),
                    builder: (_, v) => Opacity(
                      opacity: v,
                      child: Transform.translate(
                        offset: Offset(0, 40 * (1 - v)),
                        child: AspectRatio(
                          aspectRatio: 210 / 297,
                          child: DecoratedBox(
                            decoration: const BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Color(0x33000000), blurRadius: 24, offset: Offset(0, 10))]),
                            child: Image.memory(foto!, filterQuality: FilterQuality.medium, gaplessPlayback: true, semanticLabel: 'Fatura ${f.nr}, ${f.titulli}, totali ${euro(f.totali)}'),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(backgroundColor: Colors.white, surfaceTintColor: Colors.white, title: Text('Fatura ${f.nr}')),
      body: gjere
          ? Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: fleta),
              Container(
                width: 360,
                padding: const EdgeInsets.fromLTRB(26, 22, 26, 26),
                child: ListView(children: [
                  Text(euro(f.totali), style: titull(56, c: blue)),
                  const SizedBox(height: 12),
                  Text(f.titulli, style: ts(19, w: 750)),
                  Text('${f.klienti}, ${dita(f.data)}', style: ts(16, c: mut)),
                  const SizedBox(height: 18),
                  FaturaShenja(f.nenshkruar),
                  const SizedBox(height: 26),
                  for (final b in butonat) Padding(padding: const EdgeInsets.only(bottom: 10), child: b),
                  if (nenshkruhet) Text(widget.imja ? 'Nënshkruaje pasi ta marrësh mallin.' : 'Marrësi nënshkruan këtu, në telefonin e vet, ose me laps në letër.', style: ts(15, c: mut)),
                ]),
              ),
            ])
          : Column(children: [
              Expanded(child: fleta),
              SafeArea(
                top: false,
                minimum: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  if (nenshkruhet) ...[butonat.first, const SizedBox(height: 8)],
                  butonat[nenshkruhet ? 1 : 0],
                  const SizedBox(height: 8),
                  butonat.last,
                ]),
              ),
            ]),
    );
  }
}

class FaturaShenja extends StatelessWidget {
  const FaturaShenja(this.nenshkruar, {super.key});
  final bool nenshkruar;
  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerLeft,
        child: Container(
          color: nenshkruar ? blue : off,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(nenshkruar ? Icons.verified_outlined : Icons.edit_outlined, size: 17, color: nenshkruar ? Colors.white : ink),
            const SizedBox(width: 7),
            Flexible(child: Text(nenshkruar ? 'E nënshkruar' : 'Pret nënshkrimin', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(14.5, w: 750, c: nenshkruar ? Colors.white : ink))),
          ]),
        ),
      );
}

/// Karta e faturës te porosia, te klienti dhe te ekipi.
class FaturaKarta extends StatelessWidget {
  const FaturaKarta(this.f, {super.key, required this.onTap, this.bg = Colors.white, this.imja = false});
  final Fatura f;
  final bool imja;
  final VoidCallback onTap;
  final Color bg;
  @override
  Widget build(BuildContext context) => Material(
        color: imja && !f.nenshkruar ? lime : bg,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(children: [
              const Icon(Icons.receipt_long_outlined, size: 28, color: blue),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Fatura ${f.nr}', style: ts(18, w: 750, ls: -.01)),
                  Text(f.nenshkruar ? 'E vulosur dhe e nënshkruar' : (imja ? 'Prek dhe nënshkruaje' : 'Pret nënshkrimin'), style: ts(15, w: imja && !f.nenshkruar ? 650 : 500, c: imja && !f.nenshkruar ? ink : mut)),
                ]),
              ),
              const Icon(Icons.north_east_sharp, size: 22),
            ]),
          ),
        ),
      );
}

// ---------- lista e ekipit ----------
class Faturat extends StatefulWidget {
  const Faturat({super.key});
  @override
  State<Faturat> createState() => _FaturatState();
}

class _FaturatState extends State<Faturat> {
  List<Fatura>? l;
  Object? gabim;
  String q = '';

  @override
  void initState() {
    super.initState();
    _merr();
  }

  Future<void> _merr() async {
    try {
      final x = await klienti.depo.faturat();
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

  @override
  Widget build(BuildContext context) {
    if (l == null) return Center(child: gabim == null ? const CircularProgressIndicator(color: blue) : Text('$gabim', style: ts(17)));
    final g = l!.where((f) => '${f.nr} ${f.klienti} ${f.titulli} ${f.kodi}'.toLowerCase().contains(q)).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(
        onChanged: (v) => setState(() => q = v.trim().toLowerCase()),
        style: ts(16, w: 600),
        decoration: const InputDecoration(hintText: 'Numri, klienti ose kodi', prefixIcon: Icon(Icons.search_sharp), isDense: true),
      ),
      const SizedBox(height: 14),
      Expanded(
        child: g.isEmpty
            ? Align(alignment: Alignment.topLeft, child: Text(l!.isEmpty ? 'Fatura e parë del këtu kur ta dorëzosh një porosi.' : "S'u gjet asnjë faturë.", style: ts(17, c: mut)))
            : ListView.builder(
                itemCount: g.length,
                itemBuilder: (_, i) {
                  final f = g[i];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: Colors.white,
                      child: InkWell(
                        onTap: () async {
                          await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => FaturaFaqja(f, merr: (t) => klienti.depo.faturaEkipit(f.nr, t), nenshkruaj: (e, v) => klienti.depo.nenshkruajTeEkipi(f.nr, e, v))));
                          if (mounted && !f.nenshkruar) await _merr();
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(children: [
                            const Icon(Icons.receipt_long_outlined, color: blue),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text('${f.nr}, ${f.klienti}', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(18, w: 750, ls: -.01)),
                                Text('${f.titulli}, ${dita(f.data)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(15, c: mut)),
                                const SizedBox(height: 6),
                                FaturaShenja(f.nenshkruar),
                              ]),
                            ),
                            const SizedBox(width: 12),
                            Text(euro(f.totali), style: ts(20, w: 900, ls: -.02)),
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

// ---------- nënshkrimi me gisht ----------
typedef Vijat = List<List<Offset>>;

class Nenshkrimi extends StatefulWidget {
  const Nenshkrimi(this.emri, {super.key});
  final String emri;

  /// Emri i marrësit dhe vijat, me pikat nga 0 deri në 1.
  static Future<(String, Vijat)?> merr(BuildContext context, String emri) =>
      showDialog<(String, Vijat)>(context: context, barrierDismissible: false, builder: (_) => Nenshkrimi(emri));

  @override
  State<Nenshkrimi> createState() => _NenshkrimiState();
}

class _NenshkrimiState extends State<Nenshkrimi> {
  late final emri = TextEditingController(text: widget.emri);
  final Vijat vijat = [];
  String? gabim;

  @override
  void dispose() {
    emri.dispose();
    super.dispose();
  }

  void _gati() {
    final n = vijat.fold(0, (a, v) => a + v.length);
    if (emri.text.trim().length < 2) return setState(() => gabim = 'Shkruaj emrin e marrësit.');
    if (n < 5) return setState(() => gabim = 'Marrësi duhet të nënshkruajë në fushën e bardhë.');
    Navigator.pop(context, (emri.text.trim(), vijat));
  }

  @override
  Widget build(BuildContext context) => Dialog(
        backgroundColor: off,
        insetPadding: const EdgeInsets.all(14),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              Text('E mora mallin.', style: titull(36)),
              const SizedBox(height: 14),
              TextField(controller: emri, textCapitalization: TextCapitalization.words, style: ts(18, w: 650), decoration: const InputDecoration(labelText: 'Emri i marrësit')),
              const SizedBox(height: 12),
              AspectRatio(
                aspectRatio: 2.4,
                child: LayoutBuilder(builder: (context, b) {
                  Offset p(Offset o) => Offset((o.dx / b.maxWidth).clamp(0, 1), (o.dy / b.maxHeight).clamp(0, 1));
                  return Semantics(
                    label: 'Fusha e nënshkrimit',
                    // Listener e jo GestureDetector: vija nis menjëherë dhe rrëshqitja e faqes nuk e ndal.
                    child: RawGestureDetector(
                      gestures: {EagerGestureRecognizer: GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(EagerGestureRecognizer.new, (_) {})},
                      child: Listener(
                        key: const ValueKey('nenshkrimi'),
                        onPointerDown: (e) => setState(() {
                          gabim = null;
                          vijat.add([p(e.localPosition)]);
                        }),
                        onPointerMove: (e) {
                          final q = p(e.localPosition);
                          if (vijat.isNotEmpty && (q - vijat.last.last).distance > .004) setState(() => vijat.last.add(q));
                        },
                        child: CustomPaint(painter: _Vijat(vijat, vijat.fold(0, (a, v) => a + v.length)), child: const SizedBox.expand()),
                      ),
                    ),
                  );
                }),
              ),
              Row(children: [
                Expanded(child: Text(gabim ?? 'Nënshkruaj me gisht ose me mi.', style: ts(16, w: gabim == null ? 500 : 750, c: gabim == null ? mut : ink))),
                Link('Fshije', onTap: vijat.isEmpty ? null : () => setState(vijat.clear)),
              ]),
              const SizedBox(height: 6),
              Buton('Nënshkruaj dhe vulose', icon: Icons.verified_outlined, onTap: _gati),
              Center(child: Link('Mbylle', c: ink, onTap: () => Navigator.pop(context))),
            ]),
          ),
        ),
      );
}

class _Vijat extends CustomPainter {
  _Vijat(this.vijat, this.n);
  final Vijat vijat;
  final int n;
  @override
  void paint(Canvas canvas, Size s) {
    canvas.drawRect(Offset.zero & s, Paint()..color = Colors.white);
    canvas.drawRect(Rect.fromLTWH(s.width * .06, s.height * .8, s.width * .88, 2), Paint()..color = hair);
    final p = Paint()
      ..color = const Color(0xFF0B1A8C)
      ..style = PaintingStyle.stroke
      ..strokeWidth = s.width * .0075
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final v in vijat) {
      final q = [for (final o in v) Offset(o.dx * s.width, o.dy * s.height)];
      final r = Path()..moveTo(q.first.dx, q.first.dy);
      if (q.length == 1) r.lineTo(q.first.dx + .1, q.first.dy);
      for (var i = 1; i < q.length; i++) {
        final m = (q[i - 1] + q[i]) / 2;
        r.quadraticBezierTo(q[i - 1].dx, q[i - 1].dy, m.dx, m.dy);
        if (i == q.length - 1) r.lineTo(q[i].dx, q[i].dy);
      }
      canvas.drawPath(r, p);
    }
  }

  @override
  bool shouldRepaint(_Vijat o) => o.n != n || o.vijat.length != vijat.length;
}
