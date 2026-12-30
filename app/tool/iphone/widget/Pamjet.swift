import SwiftUI

enum Ng {
  static let blu = Color(red: 28 / 255, green: 58 / 255, blue: 1)
  static let lime = Color(red: 209 / 255, green: 254 / 255, blue: 3 / 255)
  static let zi = Color(red: 17 / 255, green: 17 / 255, blue: 17 / 255)
  static let zbehte = Color(red: 214 / 255, green: 220 / 255, blue: 1)
}

extension Font {
  static func titull(_ m: CGFloat) -> Font { .custom("GNKTitull", fixedSize: m) }
  static func logo(_ m: CGFloat) -> Font { .custom("GNKLogo", fixedSize: m) }
  static func fort(_ m: CGFloat) -> Font { .custom("GNKFort", fixedSize: m) }
  static func tekst(_ m: CGFloat) -> Font { .custom("GNKTekst", fixedSize: m) }
}

func diteTekst(_ d: Int) -> String { d == 1 ? "1 ditë" : "\(d) ditë" }

/// Shenja G e Gjithçka nga Kina.
struct ShenjaG: Shape {
  func path(in r: CGRect) -> Path {
    let a: [(CGFloat, CGFloat)] = [
      (163, 15), (304, 92), (237, 130), (163, 92), (82, 137), (82, 226), (163, 268), (238, 226), (238, 210), (136, 210),
      (170, 181), (136, 150), (312, 150), (312, 268), (163, 344), (16, 260), (16, 92),
    ]
    let k = min(r.width / 308, r.height / 340)
    var p = Path()
    p.addLines(a.map { CGPoint(x: r.minX + ($0.0 - 10) * k, y: r.minY + ($0.1 - 10) * k) })
    p.closeSubpath()
    return p
  }
}

struct Logo: View {
  var h: CGFloat = 22
  var body: some View {
    HStack(spacing: h * 0.24) {
      ShenjaG().fill(Ng.lime).frame(width: h * 0.906, height: h)
      Text("GJITHÇKA\nNGA KINA").font(.logo(h * 0.44)).tracking(-0.3).lineSpacing(-1).foregroundColor(.white).fixedSize()
    }
  }
}

/// Vija Kinë – Kosovë me pakon aty ku është malli.
struct Rruga: View {
  let hapi: Int
  var m: CGFloat = 30
  var baza = Color.white.opacity(0.32)

  var body: some View {
    GeometryReader { g in
      let w = g.size.width, y = g.size.height / 2, x = m / 2 + (w - m) * CGFloat(Porosia.rruga(hapi)), t = m * 0.17
      ZStack(alignment: .topLeading) {
        Rectangle().fill(baza).frame(width: w, height: t).position(x: w / 2, y: y)
        Rectangle().fill(Ng.lime).frame(width: x, height: t).position(x: x / 2, y: y)
        ForEach(0..<5) { i in
          let px = m / 2 + (w - m) * CGFloat(Porosia.rruga(i))
          Rectangle().fill(i <= hapi ? Ng.lime : Color.white.opacity(0.7)).frame(width: m * 0.3, height: m * 0.3).position(x: px, y: y)
        }
        Rectangle().fill(Ng.lime).frame(width: m, height: m).position(x: x, y: y)
        Image(systemName: Porosia.ikona(hapi)).font(.system(size: m * 0.5, weight: .bold)).foregroundColor(Ng.zi).position(x: x, y: y)
      }
    }
    .frame(height: m)
    .accessibilityHidden(true)
  }
}

struct Skajet: View {
  var ngjyra = Ng.zbehte
  var body: some View {
    HStack { Text("Kinë"); Spacer(); Text("Kosovë") }.font(.fort(13)).foregroundColor(ngjyra)
  }
}

/// Karta e plotë: ekrani i kyçur dhe widget-i i mesëm.
struct KartaPorosise: View {
  let titulli: String
  let hapi: Int
  let dite: Int?

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(alignment: .center) {
        Logo()
        Spacer(minLength: 14)
        Text(titulli).font(.tekst(14)).foregroundColor(.white).lineLimit(1)
      }
      Spacer(minLength: 6)
      HStack(alignment: .bottom) {
        Text(Porosia.emri(hapi)).font(.titull(27)).tracking(-0.5).foregroundColor(.white).lineLimit(1).minimumScaleFactor(0.65)
        Spacer(minLength: 12)
        if let dite {
          VStack(alignment: .trailing, spacing: -1) {
            Text(diteTekst(dite)).font(.titull(27)).tracking(-0.5).foregroundColor(Ng.lime)
            Text("deri në Kosovë").font(.tekst(13)).foregroundColor(Ng.zbehte)
          }.fixedSize()
        }
      }
      Spacer(minLength: 7)
      Rruga(hapi: hapi, m: 28)
      Skajet().padding(.top, 4)
    }
    .accessibilityElement(children: .combine)
  }
}

/// Widget-i i vogël i ekranit kryesor.
struct KartaVogel: View {
  let titulli: String
  let hapi: Int
  let dite: Int?

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Logo(h: 20)
      Spacer(minLength: 4)
      if let dite {
        Text(diteTekst(dite)).font(.titull(34)).tracking(-0.8).foregroundColor(Ng.lime).lineLimit(1).minimumScaleFactor(0.6)
      }
      Text(Porosia.emri(hapi)).font(dite == nil ? .titull(25) : .fort(15)).foregroundColor(.white).lineLimit(2).minimumScaleFactor(0.75)
      Text(titulli).font(.tekst(12)).foregroundColor(Ng.zbehte).lineLimit(1)
      Spacer(minLength: 6)
      Rruga(hapi: hapi, m: 22)
    }
    .accessibilityElement(children: .combine)
  }
}

struct PaPorosi: View {
  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      Logo(h: 20)
      Spacer(minLength: 4)
      Text("E pe diku?").font(.titull(22)).foregroundColor(.white)
      Text("Porosia jote del këtu.").font(.tekst(14)).foregroundColor(Ng.zbehte)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
  }
}

/// Nën orë, në ekranin e kyçur. iOS e ngjyros vetë me një ngjyrë.
struct KycurGjere: View {
  let hapi: Int
  let dite: Int?

  var body: some View {
    VStack(alignment: .leading, spacing: 3) {
      HStack(alignment: .firstTextBaseline) {
        Text(Porosia.emri(hapi)).font(.fort(15)).lineLimit(1).minimumScaleFactor(0.7)
        Spacer(minLength: 6)
        if let dite { Text(diteTekst(dite)).font(.titull(16)) }
      }
      GeometryReader { g in
        let w = g.size.width, x = 7 + (w - 14) * CGFloat(Porosia.rruga(hapi)), y = g.size.height / 2
        ZStack(alignment: .topLeading) {
          Rectangle().opacity(0.3).frame(width: w, height: 4).position(x: w / 2, y: y)
          Rectangle().frame(width: x, height: 4).position(x: x / 2, y: y)
          Rectangle().frame(width: 14, height: 14).position(x: x, y: y)
        }
      }.frame(height: 14)
      HStack { Text("Kinë"); Spacer(); Text("Kosovë") }.font(.fort(12)).opacity(0.8)
    }
    .accessibilityElement(children: .combine)
  }
}
