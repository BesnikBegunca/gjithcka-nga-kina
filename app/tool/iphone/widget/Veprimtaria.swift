import ActivityKit
import Foundation

/// Karta e porosisë në ekranin e kyçur dhe te Dynamic Island. Emrat i përdor edhe serveri (server/njoftimet.py).
@available(iOS 16.2, *)
struct PorosiaAttributes: ActivityAttributes {
  struct ContentState: Codable, Hashable {
    var hapi: Int
    var arrin: String
  }

  var nr: Int
  var titulli: String
}
