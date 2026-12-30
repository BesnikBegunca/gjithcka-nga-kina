import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'store.dart';
import 'theme.dart';

/// Ikona e çdo hapi, e njëjtë te ndjekja, rruga dhe lista.
IconData ikona(String s) => switch (s) {
      'new' => Icons.outbox_outlined,
      'searching' => Icons.travel_explore_sharp,
      'offered' => Icons.sell_outlined,
      'accepted' => Icons.handshake_outlined,
      'paid' => Icons.credit_card_sharp,
      'depot' => Icons.warehouse_outlined,
      'transit' => Icons.directions_boat_outlined,
      'customs' => Icons.account_balance_outlined,
      'delivered' => Icons.home_outlined,
      _ => Icons.block_sharp,
    };

/// Kush i ka fikur lëvizjet te cilësimet e telefonit, e sheh menjëherë pamjen e fundit.
bool paLevizje(BuildContext c) => MediaQuery.maybeDisableAnimationsOf(c) ?? false;

/// Vlerë që shkon nga 0 në 1 një herë, kur del pjesa në ekran.
class Rritje extends StatelessWidget {
  const Rritje({super.key, required this.koha, required this.builder, this.kurba = Curves.easeOutCubic});
  final Duration koha;
  final Curve kurba;
  final Widget Function(BuildContext, double) builder;
  @override
  Widget build(BuildContext context) => paLevizje(context)
      ? builder(context, 1)
      : TweenAnimationBuilder<double>(tween: Tween(begin: 0, end: 1), duration: koha, curve: kurba, builder: (c, v, _) => builder(c, v));
}

/// Hyrje e lehtë nga poshtë, me radhë sipas vendit në listë.
class Hyrje extends StatelessWidget {
  const Hyrje({super.key, this.radha = 0, required this.child});
  final int radha;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final vonesa = min(radha, 8) * 60, gjithsej = vonesa + 380;
    return Rritje(
      koha: Duration(milliseconds: gjithsej),
      kurba: Interval(vonesa / gjithsej, 1, curve: Curves.easeOutCubic),
      builder: (_, v) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 22 * (1 - v)), child: child)),
    );
  }
}

/// Shuma që numëron deri te totali.
class EuroQeRritet extends StatelessWidget {
  const EuroQeRritet(this.cent, {super.key, required this.style});
  final int cent;
  final TextStyle style;
  @override
  Widget build(BuildContext context) => paLevizje(context)
      ? Text(euro(cent), textScaler: TextScaler.noScaling, style: style)
      : TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: cent.toDouble()),
          duration: const Duration(milliseconds: 800),
          curve: Curves.easeOutCubic,
          builder: (_, v, __) => Text(v >= cent ? euro(cent) : euro((v / 100).round() * 100), textScaler: TextScaler.noScaling, semanticsLabel: euro(cent), style: style),
        );
}

// ---------- shenja e konfirmimit ----------
class _TikP extends CustomPainter {
  const _TikP(this.v, this.c, this.k);
  final double v, k;
  final Color c;
  @override
  void paint(Canvas canvas, Size s) {
    final p = Path()
      ..moveTo(s.width * .2, s.height * .53)
      ..lineTo(s.width * .42, s.height * .74)
      ..lineTo(s.width * .81, s.height * .28);
    final m = p.computeMetrics().first;
    canvas.drawPath(
        m.extractPath(0, m.length * v),
        Paint()
          ..color = c
          ..style = PaintingStyle.stroke
          ..strokeWidth = s.width * k);
  }

  @override
  bool shouldRepaint(_TikP o) => o.v != v;
}

/// Katror lime ku vizatohet shenja ✓.
class Tik extends StatelessWidget {
  const Tik({super.key, this.m = 96});
  final double m;
  @override
  Widget build(BuildContext context) => Rritje(
        koha: const Duration(milliseconds: 620),
        kurba: Curves.linear,
        builder: (_, v) {
          final a = Curves.easeOutBack.transform((v / .55).clamp(0, 1).toDouble()), b = Curves.easeOutCubic.transform(((v - .4) / .6).clamp(0, 1).toDouble());
          return Transform.scale(scale: a, child: Container(width: m, height: m, color: lime, child: CustomPaint(painter: _TikP(b, ink, .13))));
        },
      );
}

// ---------- verifikimi i kodit ----------
/// Barkodi skanohet derisa serveri e gjen porosinë, pastaj del ✓. Kthen porosinë ose gabimin.
class Verifikimi extends StatefulWidget {
  const Verifikimi(this.kodi, {super.key});
  final String kodi;

  /// Kthen porosinë; Gabim kur kodi nuk ekziston.
  static Future<Kerkesa> hap(BuildContext context, String kodi) async {
    final r = await showDialog<Object>(context: context, barrierDismissible: false, barrierColor: const Color(0xE61C3AFF), builder: (_) => Verifikimi(kodi));
    if (r is Kerkesa) return r;
    throw r is Gabim ? r : Gabim('Verifikimi u ndal.');
  }

  @override
  State<Verifikimi> createState() => _VerifikimiState();
}

class _VerifikimiState extends State<Verifikimi> with SingleTickerProviderStateMixin {
  late final a = AnimationController(vsync: this, duration: const Duration(milliseconds: 650));
  Kerkesa? k;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _nis());
  }

  Future<void> _nis() async {
    final shpejt = paLevizje(context), nav = Navigator.of(context);
    Object? r;
    // Rrezja kalon së paku dy herë, që skanimi të shihet edhe kur serveri përgjigjet menjëherë.
    final kerkimi = klienti.depo.gjurmo(widget.kodi).then<void>((x) => r = x, onError: (Object e) => r = e is Gabim ? e : Gabim('Diçka shkoi keq. Provo përsëri.'));
    if (shpejt) {
      await kerkimi;
    } else {
      for (var i = 0; mounted && (i < 2 || r == null); i++) {
        try {
          await (i.isEven ? a.forward() : a.reverse()).orCancel;
        } on TickerCanceled {
          return;
        }
      }
    }
    if (!mounted) return;
    if (r is Kerkesa) {
      setState(() => k = r as Kerkesa);
      HapticFeedback.mediumImpact();
      if (!shpejt) await Future<void>.delayed(const Duration(milliseconds: 1050));
    } else {
      HapticFeedback.heavyImpact();
    }
    if (mounted) nav.pop(r);
  }

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Center(
        child: Material(
          color: Colors.transparent,
          child: Container(
            width: 300,
            color: off,
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(
                height: 118,
                child: k != null
                    ? const Center(child: Tik(m: 104))
                    : Stack(clipBehavior: Clip.none, children: [
                        const Positioned.fill(child: Barkodi()),
                        AnimatedBuilder(
                          animation: a,
                          builder: (_, __) {
                            final v = Curves.easeInOut.transform(a.value);
                            return Positioned(
                              left: 256 * v - 3, top: -9, bottom: -9, width: 6, //
                              child: const DecoratedBox(decoration: BoxDecoration(color: blue, boxShadow: [BoxShadow(color: Color(0x991C3AFF), blurRadius: 18, spreadRadius: 5)])),
                            );
                          },
                        ),
                      ]),
              ),
              const SizedBox(height: 22),
              Text(k == null ? 'Po e verifikoj' : 'U gjet', textAlign: TextAlign.center, style: titull(32)),
              const SizedBox(height: 6),
              Text(k == null ? widget.kodi.toUpperCase() : k!.title, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(17, w: 600, c: mut)),
            ]),
          ),
        ),
      );
}

// ---------- rruga Kinë – Kosovë ----------
const _vendet = [0.0, .22, .52, .8, 1.0];

/// Malli niset nga Kina dhe lëviz deri te hapi ku është; ikonat ndizen kur kalon.
class Rruga extends StatelessWidget {
  const Rruga(this.k, {super.key});
  final Kerkesa k;

  @override
  Widget build(BuildContext context) {
    final at = max(0, hapat.indexOf(k.status)), d = k.dite;
    return Semantics(
      label: '${emri(k.status)}${d == null ? '' : ', edhe $d ditë deri në Kosovë'}',
      excludeSemantics: true,
      child: Container(
        color: blue,
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        child: Rritje(
          koha: Duration(milliseconds: 700 + at * 300),
          kurba: Curves.easeInOutCubic,
          builder: (context, v) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(child: Text(k.status == 'delivered' ? 'Mbërriti' : emri(k.status), style: titull(30, c: Colors.white))),
              if (d != null) ...[
                const SizedBox(width: 12),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text('${(d + (1 - v) * min(30, 60 - min(d, 60) + 5)).round()} ${'ditë'}', style: titull(34, c: lime)),
                  Text('rreth ${dita(k.arrin)}', style: ts(15, w: 600, c: Colors.white)),
                ]),
              ],
            ]),
            const SizedBox(height: 18),
            LayoutBuilder(builder: (context, b) {
              const m = 44.0, p = 26.0;
              final w = b.maxWidth, x = _vendet[at] * v;
              double qendra(double t) => m / 2 + (w - m) * t;
              return SizedBox(
                height: m,
                child: Stack(clipBehavior: Clip.none, children: [
                  Positioned(left: qendra(0), right: m / 2, top: m / 2 - 3, height: 6, child: const ColoredBox(color: Color(0x52FFFFFF))),
                  Positioned(left: qendra(0), width: (w - m) * x, top: m / 2 - 3, height: 6, child: const ColoredBox(color: lime)),
                  for (final (i, t) in _vendet.indexed)
                    Positioned(
                      left: qendra(t) - p / 2, top: (m - p) / 2, width: p, height: p, //
                      child: Container(
                        color: x >= t - .001 ? lime : const Color(0xFF6F83FF),
                        child: Icon(ikona(hapat[i]), size: 17, color: x >= t - .001 ? ink : Colors.white),
                      ),
                    ),
                  Positioned(
                    left: qendra(x) - m / 2,
                    top: sin(v * pi * (at * 2 + 1)).abs() * -5 * (1 - v),
                    width: m,
                    height: m,
                    child: Container(color: lime, child: Icon(v < .98 ? Icons.inventory_2_outlined : ikona(k.status), size: 27, color: ink)),
                  ),
                ]),
              );
            }),
            const SizedBox(height: 7),
            Row(children: [Text('Kinë', style: ts(15, w: 700, c: Colors.white)), const Spacer(), Text('Kosovë', style: ts(15, w: 700, c: Colors.white))]),
          ]),
        ),
      ),
    );
  }
}

// ---------- kërkesa u dërgua ----------
class UDergua extends StatelessWidget {
  const UDergua(this.kodi, {super.key});
  final String kodi;
  @override
  Widget build(BuildContext context) => Dialog(
        backgroundColor: blue,
        insetPadding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(26),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Align(alignment: Alignment.centerLeft, child: Tik(m: 84)),
              const SizedBox(height: 22),
              Hyrje(radha: 4, child: Text('Kërkesa u nis.', style: titull(42, c: Colors.white))),
              const SizedBox(height: 10),
              Hyrje(radha: 5, child: Text('Tash i krahasojmë çmimet në Kinë. Me këtë kod e sheh kurdo ku është porosia:', style: ts(17, c: Colors.white))),
              const SizedBox(height: 16),
              Hyrje(
                radha: 6,
                child: Container(color: lime, padding: const EdgeInsets.symmetric(vertical: 14), child: FittedBox(fit: BoxFit.scaleDown, child: Text(kodi, style: ts(30, w: 900, ls: .02, h: 1.1)))),
              ),
              const SizedBox(height: 20),
              Buton('Në rregull', icon: Icons.check_sharp, bg: Colors.white, onTap: () => Navigator.pop(context)),
            ]),
          ),
        ),
      );
}
