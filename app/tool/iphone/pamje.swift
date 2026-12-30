// Vizaton widget-in në Mac, vetëm për ta parë.
// swiftc -parse-as-library widget/Porosia.swift widget/Pamjet.swift pamje.swift -o pamje && ./pamje dalja.png
import AppKit
import CoreText
import SwiftUI

@main
struct Pamje {
  @MainActor static func main() {
    for f in ["GNKTitull", "GNKLogo", "GNKTekst", "GNKFort"] {
      CTFontManagerRegisterFontsForURL(URL(fileURLWithPath: "tool/iphone/widget/\(f).ttf") as CFURL, .process, nil)
    }
    let ditet: [Int?] = [nil, 38, 31, 4, nil], t = ["Kolltuk bouclé, i kaltër", "Solarium horizontal", "Kolltuk bouclé, i kaltër", "Set dentar R4", "Projektor"]
    let v = HStack(alignment: .top, spacing: 16) {
      ForEach(0..<5) { h in
        VStack(alignment: .leading, spacing: 16) {
          KartaPorosise(titulli: t[h], hapi: h, dite: ditet[h]).padding(.horizontal, 18).padding(.vertical, 15).frame(width: 360, height: 158).background(Ng.blu).cornerRadius(24)
          HStack(spacing: 16) {
            KartaVogel(titulli: t[h], hapi: h, dite: ditet[h]).padding(16).frame(width: 158, height: 158).background(Ng.blu).cornerRadius(24)
            KycurGjere(hapi: h, dite: ditet[h]).foregroundColor(.white).frame(width: 160, height: 72)
          }
          VStack(spacing: 4) { Rruga(hapi: h, m: 26); Skajet() }.padding(22).frame(width: 360).background(Color.black).cornerRadius(40)
        }
      }
    }.padding(20).background(Color(white: 0.45))
    // Pa Metal: Mac-ët e GitHub-it s'kanë kartelë grafike.
    let h = NSHostingView(rootView: v)
    h.frame = NSRect(origin: .zero, size: h.fittingSize)
    let w = NSWindow(contentRect: h.frame, styleMask: .borderless, backing: .buffered, defer: false)
    w.contentView = h
    h.layoutSubtreeIfNeeded()
    RunLoop.main.run(until: Date().addingTimeInterval(1))
    guard let b = h.bitmapImageRepForCachingDisplay(in: h.bounds) else { exit(1) }
    h.cacheDisplay(in: h.bounds, to: b)
    guard let d = b.representation(using: .png, properties: [:]) else { exit(1) }
    try! d.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
  }
}
