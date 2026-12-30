import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'animacione.dart';
import 'store.dart';

const blue = Color(0xFF1C3AFF);
const lime = Color(0xFFD1FE03);
const off = Color(0xFFF0F1EC);
const ink = Color(0xFF111111);
const mut = Color(0xFF55564F);
const hair = Color(0xFFD9DAD2);

/// Archivo me peshë dhe gjerësi të lirë, si te postimet e tyre.
TextStyle ts(double size, {double w = 500, double wd = 100, Color c = ink, double h = 1.3, double ls = 0}) => TextStyle(
      fontFamily: 'Archivo',
      fontSize: size,
      fontWeight: FontWeight.values[(w / 100).round().clamp(1, 9) - 1],
      fontVariations: [FontVariation('wght', w), FontVariation('wdth', wd)],
      color: c,
      height: h,
      letterSpacing: ls * size,
    );

TextStyle titull(double size, {Color c = ink, double wd = 80}) => ts(size, w: 900, wd: wd, c: c, h: .98, ls: -.02);

ThemeData tema() => ThemeData(
      useMaterial3: true,
      fontFamily: 'Archivo',
      scaffoldBackgroundColor: off,
      colorScheme: ColorScheme.fromSeed(seedColor: blue, primary: blue, onPrimary: Colors.white, surface: off),
      splashFactory: InkSparkle.splashFactory,
      textTheme: TextTheme(bodyLarge: ts(17), bodyMedium: ts(16), labelLarge: ts(16, w: 700)),
      appBarTheme: AppBarTheme(
          backgroundColor: off, surfaceTintColor: off, elevation: 0, centerTitle: true, titleTextStyle: ts(19, w: 800, ls: -.02)),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        labelStyle: ts(16, c: mut),
        hintStyle: ts(16, c: mut),
        errorMaxLines: 2,
        contentPadding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
        border: const UnderlineInputBorder(borderSide: BorderSide(width: 2.5)),
        enabledBorder: const UnderlineInputBorder(borderSide: BorderSide(width: 2.5)),
        focusedBorder: const UnderlineInputBorder(borderSide: BorderSide(width: 2.5, color: blue)),
      ),
      datePickerTheme: DatePickerThemeData(
          backgroundColor: Colors.white, surfaceTintColor: Colors.white, shape: const RoundedRectangleBorder(), headerHeadlineStyle: titull(30), headerHelpStyle: ts(15, w: 600)),
      dialogTheme: const DialogThemeData(backgroundColor: Colors.white, shape: RoundedRectangleBorder()),
      snackBarTheme: SnackBarThemeData(
          backgroundColor: ink, contentTextStyle: ts(16, c: Colors.white), behavior: SnackBarBehavior.floating, shape: const RoundedRectangleBorder()),
    );

// ---------- shenja ----------
const _g = [
  [163.0, 15.0, 304.0, 92.0, 237.0, 130.0, 163.0, 92.0, 82.0, 137.0, 82.0, 226.0, 163.0, 268.0, 238.0, 226.0],
  [238.0, 210.0, 136.0, 210.0, 170.0, 181.0, 136.0, 150.0, 312.0, 150.0, 312.0, 268.0, 163.0, 344.0, 16.0, 260.0, 16.0, 92.0],
];

class _GP extends CustomPainter {
  const _GP(this.c);
  final Color c;
  @override
  void paint(Canvas canvas, Size s) {
    final k = min(s.width / 308, s.height / 340), a = [..._g[0], ..._g[1]];
    canvas.scale(k);
    canvas.translate(-10, -10);
    canvas.drawPath(Path()..addPolygon([for (var i = 0; i < a.length; i += 2) Offset(a[i], a[i + 1])], true), Paint()..color = c);
  }

  @override
  bool shouldRepaint(_GP o) => o.c != c;
}

class Shenja extends StatelessWidget {
  const Shenja(this.h, {super.key, this.c = blue});
  final double h;
  final Color c;
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size(h * 308 / 340, h), painter: _GP(c));
}

class Logo extends StatelessWidget {
  const Logo({super.key, this.h = 38, this.mark = blue, this.text = ink});
  final double h;
  final Color mark, text;
  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Gjithçka nga Kina',
        excludeSemantics: true,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Shenja(h, c: mark),
          SizedBox(width: h * .2),
          Text('GJITHÇKA\nNGA KINA',
              textScaler: TextScaler.noScaling, style: ts(h * .44, w: 900, wd: 112, c: text, h: 1.0, ls: -.03)),
        ]),
      );
}

class Barkodi extends StatelessWidget {
  const Barkodi({super.key});
  @override
  Widget build(BuildContext context) => CustomPaint(painter: _Bar());
}

class _Bar extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final r = Random(3), p = Paint()..color = ink;
    final u = s.width / 170;
    for (var x = 0.0; x < s.width - 4 * u;) {
      final w = const [1, 1, 2, 3, 4][r.nextInt(5)] * u;
      canvas.drawRect(Rect.fromLTWH(x, 0, w, s.height), p);
      x += w + const [1, 1, 2, 3][r.nextInt(4)] * u;
    }
  }

  @override
  bool shouldRepaint(_Bar o) => false;
}

class _Arrow extends CustomPainter {
  const _Arrow(this.c, this.k);
  final Color c;
  final double k;
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = k;
    final m = s.height / 2, x = s.width - k * .8;
    canvas.drawLine(Offset(0, m), Offset(x, m), p);
    canvas.drawPath(Path()..addPolygon([Offset(x - m + k / 2, k / 2), Offset(x, m), Offset(x - m + k / 2, s.height - k / 2)], false), p);
  }

  @override
  bool shouldRepaint(_Arrow o) => o.c != c;
}

class _Zbulo extends CustomClipper<Rect> {
  const _Zbulo(this.v);
  final double v;
  @override
  Rect getClip(Size s) => Rect.fromLTWH(0, 0, s.width * v, s.height);
  @override
  bool shouldReclip(_Zbulo o) => o.v != v;
}

/// "CN → XK" me barkod, si te postimet.
class Etiketa extends StatelessWidget {
  const Etiketa({super.key});
  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Nga Kina në Kosovë',
        excludeSemantics: true,
        child: Container(
          color: lime,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Column(children: [
            Row(children: [
              Text('CN', textScaler: TextScaler.noScaling, style: ts(42, w: 900, h: 1.15, ls: -.03)),
              const SizedBox(width: 10),
              Expanded(
                child: Rritje(
                  koha: const Duration(milliseconds: 700),
                  builder: (_, v) => Align(alignment: Alignment.centerLeft, child: FractionallySizedBox(widthFactor: .25 + .75 * v, child: const SizedBox(height: 32, child: CustomPaint(painter: _Arrow(ink, 7))))),
                ),
              ),
              const SizedBox(width: 10),
              Text('XK', textScaler: TextScaler.noScaling, style: ts(42, w: 900, h: 1.15, ls: -.03)),
            ]),
            const SizedBox(height: 8),
            Rritje(
              koha: const Duration(milliseconds: 900),
              builder: (_, v) => ClipRect(child: Align(alignment: Alignment.centerLeft, widthFactor: 1, child: ClipRect(clipper: _Zbulo(v), child: SizedBox(height: 40, width: double.infinity, child: CustomPaint(painter: _Bar()))))),
            ),
          ]),
        ),
      );
}

// ---------- butonat dhe fushat ----------
class Buton extends StatelessWidget {
  const Buton(this.label, {super.key, required this.onTap, this.icon = Icons.north_east_sharp, this.bg = lime, this.fg = ink, this.h = 62, this.busy = false});
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final Color bg, fg;
  final double h;
  final bool busy;
  @override
  Widget build(BuildContext context) => FilledButton(
        onPressed: busy ? null : onTap,
        style: FilledButton.styleFrom(
          minimumSize: Size(0, h),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          backgroundColor: bg,
          foregroundColor: fg,
          disabledBackgroundColor: hair,
          disabledForegroundColor: mut,
          shape: const RoundedRectangleBorder(),
        ),
        child: Row(children: [
          Expanded(child: Text(label, style: ts(h > 50 ? 20 : 16, w: 800, c: onTap == null || busy ? mut : fg, h: 1.15, ls: -.02))),
          if (busy)
            const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 3, color: ink))
          else if (icon != null)
            Icon(icon, size: h > 50 ? 24 : 20),
        ]),
      );
}

class Link extends StatelessWidget {
  const Link(this.label, {super.key, required this.onTap, this.c = blue});
  final String label;
  final VoidCallback? onTap;
  final Color c;
  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(minimumSize: const Size(48, 48), foregroundColor: c, shape: const RoundedRectangleBorder()),
        child: Text(label, style: ts(17, w: 750, c: c, ls: -.01)),
      );
}

class Segment extends StatelessWidget {
  const Segment(this.items, {super.key, required this.at, required this.onChanged, this.ikonat});
  final List<String> items;
  final List<IconData>? ikonat;
  final int at;
  final ValueChanged<int> onChanged;
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(border: Border.all(width: 2.5)),
        child: Row(children: [
          for (final (i, t) in items.indexed)
            Expanded(
              child: Semantics(
                button: true,
                selected: i == at,
                child: InkWell(
                  onTap: () => onChanged(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    color: i == at ? ink : off,
                    height: 50,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(children: [
                        if (ikonat != null) ...[Icon(ikonat![i], size: 21, color: i == at ? lime : blue), const SizedBox(width: 8)],
                        Text(t, style: ts(17, w: 750, c: i == at ? Colors.white : ink)),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
        ]),
      );
}

final _mem = <String, Uint8List>{};

/// Foto nga aplikacioni (assets/…), nga serveri (https://…) ose e ruajtur në pajisje (data:…).
class Foto extends StatelessWidget {
  const Foto(this.src, {super.key, this.fit = BoxFit.cover, this.label});
  final String? src;
  final BoxFit fit;
  final String? label;
  @override
  Widget build(BuildContext context) {
    final s = src;
    const bosh = Center(child: Icon(Icons.inventory_2_outlined, color: mut, size: 30));
    if (s == null || s.isEmpty) return bosh;
    Widget err(BuildContext _, Object __, StackTrace? ___) => bosh;
    if (s.startsWith('assets/')) return Image.asset(s, fit: s.endsWith('.png') ? BoxFit.contain : fit, semanticLabel: label, excludeFromSemantics: label == null);
    if (s.startsWith('data:')) {
      final b = _mem.putIfAbsent(s, () => base64Decode(s.substring(s.indexOf(',') + 1)));
      return Image.memory(b, fit: fit, gaplessPlayback: true, errorBuilder: err, semanticLabel: label, excludeFromSemantics: label == null);
    }
    return Image.network(s, fit: fit, errorBuilder: err, semanticLabel: label, excludeFromSemantics: label == null);
  }
}

class Gjendja extends StatelessWidget {
  const Gjendja(this.status, {super.key, this.klient = false});
  final String status;

  /// Klienti e lexon ndryshe të njëjtën gjendje.
  final bool klient;
  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (status) {
      'new' => klient ? (hair, ink) : (lime, ink),
      'searching' || 'paid' || 'depot' || 'transit' || 'customs' => (blue, Colors.white),
      'offered' => klient ? (lime, ink) : (ink, Colors.white),
      'accepted' => (ink, Colors.white),
      _ => (hair, ink),
    };
    return Container(
      decoration: BoxDecoration(color: bg, border: Border.all(width: 1.5, color: status == 'new' && !klient ? ink : bg)),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(ikona(status), size: 16, color: fg),
        const SizedBox(width: 6),
        Text(klient ? const {'new': 'U dërgua', 'offered': 'Erdhi oferta', 'accepted': 'E pranove'}[status] ?? emri(status) : emri(status), style: ts(14, w: 750, c: fg, h: 1.2)),
      ]),
    );
  }
}

void njofto(BuildContext context, Object msg) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text('$msg'), width: MediaQuery.sizeOf(context).width > 700 ? 460 : null));

Future<bool> pyet(BuildContext context, String t, String body, String yes) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(t, style: titull(28)),
        content: Text(body, style: ts(17)),
        actions: [Link('Jo', onTap: () => Navigator.pop(c, false), c: ink), Link(yes, onTap: () => Navigator.pop(c, true))],
      ),
    ) ??
    false;
