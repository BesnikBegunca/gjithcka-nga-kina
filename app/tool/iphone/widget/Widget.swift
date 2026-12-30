import ActivityKit
import SwiftUI
import WidgetKit

@main
struct GjithckaWidgets: WidgetBundle {
  var body: some Widget {
    PorosiaWidget()
    PorosiaLive()
  }
}

struct Hyrja: TimelineEntry {
  let date: Date
  let p: Porosia?
}

struct Furnizuesi: TimelineProvider {
  func placeholder(in context: Context) -> Hyrja { shembull() }

  func getSnapshot(in context: Context, completion: @escaping (Hyrja) -> Void) {
    let p = Depo.lexo()
    completion(p == nil && context.isPreview ? shembull() : Hyrja(date: Date(), p: p))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<Hyrja>) -> Void) {
    guard let p = Depo.lexo() else {
      completion(Timeline(entries: [Hyrja(date: Date(), p: nil)], policy: .never)) // Aplikacioni e rifreskon kur ka porosi.
      return
    }
    rifresko(p) { e in
      // Numri i ditëve ndërrohet në mesnatë edhe pa internet.
      let tani = Date(), k = Calendar.current
      var l = [Hyrja(date: tani, p: e)]
      for i in 1...6 {
        if let d = k.date(byAdding: .day, value: i, to: k.startOfDay(for: tani)) { l.append(Hyrja(date: d, p: e)) }
      }
      completion(Timeline(entries: l, policy: .after(tani.addingTimeInterval(2 * 3600))))
    }
  }

  private func shembull() -> Hyrja {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.dateFormat = "yyyy-MM-dd"
    return Hyrja(date: Date(), p: Porosia(nr: 0, celesi: "", titulli: "Kolltuk bouclé", hapi: 2, arrin: f.string(from: Date().addingTimeInterval(31 * 86400))))
  }

  /// Gjendja e re nga serveri; pa internet mbetet e fundit.
  private func rifresko(_ p: Porosia, _ gati: @escaping (Porosia?) -> Void) {
    guard let r = Serveri.kerkesa("/kerkesat/\(p.nr)", celesi: p.celesi) else { return gati(p) }
    URLSession.shared.dataTask(with: r) { d, _, _ in
      guard let d, let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any], let s = j["status"] as? String else { return gati(p) }
      guard let h = Porosia.gjendjet.firstIndex(of: s) else { return gati(s == "cancelled" ? nil : p) }
      var e = p
      e.hapi = h
      e.arrin = j["arrin"] as? String ?? ""
      if e != p, Depo.lexo()?.nr == p.nr { Depo.shkruaj(e) }
      gati(e)
    }.resume()
  }
}

struct PorosiaWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "Porosia", provider: Furnizuesi()) { PorosiaPamja(e: $0) }
      .configurationDisplayName("Porosia ime")
      .description("Ku është malli dhe sa ditë i duhen deri në Kosovë.")
      .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryCircular, .accessoryInline])
      .contentMarginsDisabled()
  }
}

struct PorosiaPamja: View {
  @Environment(\.widgetFamily) private var lloji
  let e: Hyrja

  var body: some View {
    let h = e.p?.hapi ?? 0, d = e.p.flatMap { Porosia.dite($0.arrin, hapi: $0.hapi, nga: e.date) }
    switch lloji {
    case .accessoryInline:
      Group {
        if e.p == nil { Text("Gjithçka nga Kina") } else { Label(d.map { "\(Porosia.emri(h)), \(diteTekst($0))" } ?? Porosia.emri(h), systemImage: Porosia.ikona(h)) }
      }.sfond(nil)
    case .accessoryCircular:
      Group {
        if e.p == nil {
          ShenjaG().frame(width: 27, height: 30)
        } else {
          Gauge(value: Porosia.rruga(h)) {
            Image(systemName: Porosia.ikona(h))
          } currentValueLabel: {
            if let d { Text("\(d)").font(.titull(20)) } else { Image(systemName: Porosia.ikona(h)) }
          }
          .gaugeStyle(.accessoryCircular)
          .accessibilityLabel(d.map { "\(Porosia.emri(h)), edhe \(diteTekst($0))" } ?? Porosia.emri(h))
        }
      }.sfond(nil)
    case .accessoryRectangular:
      Group {
        if e.p == nil { Text("Porosia jote del këtu").font(.fort(14)) } else { KycurGjere(hapi: h, dite: d) }
      }.sfond(nil)
    case .systemSmall:
      Group { if let p = e.p { KartaVogel(titulli: p.titulli, hapi: h, dite: d) } else { PaPorosi() } }.padding(16).sfond(Ng.blu)
    default:
      Group { if let p = e.p { KartaPorosise(titulli: p.titulli, hapi: h, dite: d) } else { PaPorosi() } }.padding(18).sfond(Ng.blu)
    }
  }
}

extension View {
  @ViewBuilder func sfond(_ c: Color?) -> some View {
    if #available(iOS 17.0, *) {
      containerBackground(for: .widget) { c ?? .clear }
    } else {
      frame(maxWidth: .infinity, maxHeight: .infinity).background(c ?? .clear)
    }
  }
}

struct PorosiaLive: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: PorosiaAttributes.self) { c in
      KartaPorosise(titulli: c.attributes.titulli, hapi: c.state.hapi, dite: Porosia.dite(c.state.arrin, hapi: c.state.hapi, nga: Date()))
        .padding(.horizontal, 18).padding(.vertical, 15)
        .frame(height: 158)
        .activityBackgroundTint(Ng.blu)
        .activitySystemActionForegroundColor(.white)
    } dynamicIsland: { c in
      let h = c.state.hapi, d = Porosia.dite(c.state.arrin, hapi: h, nga: Date())
      return DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          VStack(alignment: .leading, spacing: 1) {
            Text(Porosia.emri(h)).font(.titull(20)).lineLimit(1).minimumScaleFactor(0.6)
            Text(c.attributes.titulli).font(.tekst(13)).foregroundColor(Ng.zbehte).lineLimit(1)
          }.padding(.leading, 6)
        }
        DynamicIslandExpandedRegion(.trailing) {
          if let d { Text(diteTekst(d)).font(.titull(22)).foregroundColor(Ng.lime).padding(.trailing, 6) } else { ShenjaG().fill(Ng.lime).frame(width: 25, height: 28).padding(.trailing, 6) }
        }
        DynamicIslandExpandedRegion(.bottom) {
          VStack(spacing: 4) {
            Rruga(hapi: h, m: 26)
            Skajet()
          }.padding(.horizontal, 6).padding(.top, 4)
        }
      } compactLeading: {
        Image(systemName: Porosia.ikona(h)).foregroundColor(Ng.lime)
      } compactTrailing: {
        Text(d.map(diteTekst) ?? "\(h + 1)/5").font(.fort(14)).foregroundColor(Ng.lime)
      } minimal: {
        Image(systemName: Porosia.ikona(h)).foregroundColor(Ng.lime)
      }
      .keylineTint(Ng.lime)
    }
  }
}
