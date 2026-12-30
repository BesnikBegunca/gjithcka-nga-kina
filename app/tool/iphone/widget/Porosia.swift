import Foundation
import Security

/// Porosia që e ndjek klienti. Aplikacioni e ruan te zinxhiri i përbashkët; widget-i e lexon dhe e rifreskon vetë.
struct Porosia: Codable, Hashable {
  var nr: Int
  var celesi: String
  var titulli: String
  var hapi: Int
  var arrin: String

  static let gjendjet = ["paid", "depot", "transit", "customs", "delivered"]
  static let fundi = gjendjet.count - 1

  private static func zgjidh(_ l: [String], _ h: Int) -> String { l[min(max(h, 0), l.count - 1)] }

  static func emri(_ h: Int) -> String { zgjidh(["U pagua", "Te depoja në Kinë", "Në rrugë", "Te dogana", "Mbërriti"], h) }
  static func ikona(_ h: Int) -> String { zgjidh(["creditcard.fill", "shippingbox.fill", "ferry.fill", "building.columns.fill", "checkmark"], h) }

  /// Sa e ka bërë rrugën, 0 (Kina) deri 1 (Kosova).
  static func rruga(_ h: Int) -> Double { [0, 0.18, 0.5, 0.82, 1][min(max(h, 0), 4)] }

  /// Ditët deri te arritja; nil kur s'ka datë, ka kaluar ose malli ka mbërri.
  static func dite(_ arrin: String, hapi: Int, nga: Date) -> Int? {
    let f = DateFormatter()
    f.calendar = Calendar(identifier: .gregorian)
    f.locale = Locale(identifier: "en_US_POSIX")
    f.dateFormat = "yyyy-MM-dd"
    guard hapi < fundi, let a = f.date(from: arrin) else { return nil }
    let k = Calendar.current
    let d = k.dateComponents([.day], from: k.startOfDay(for: nga), to: k.startOfDay(for: a)).day ?? 0
    return d > 0 ? d : nil
  }
}

/// Lidhja me serverin. Bosh te versioni prove.
enum Serveri {
  static let adresa = Bundle.main.object(forInfoDictionaryKey: "Serveri") as? String ?? ""

  static func kerkesa(_ rruga: String, celesi: String, trupi: [String: Any]? = nil) -> URLRequest? {
    guard adresa.hasPrefix("https://"), let u = URL(string: adresa + rruga) else { return nil }
    var r = URLRequest(url: u, timeoutInterval: 15)
    r.setValue(celesi, forHTTPHeaderField: "X-Token")
    if let trupi {
      r.httpMethod = "POST"
      r.setValue("application/json", forHTTPHeaderField: "Content-Type")
      r.httpBody = try? JSONSerialization.data(withJSONObject: trupi)
    }
    return r
  }
}

/// Ruajtja e përbashkët mes aplikacionit dhe widget-it.
enum Depo {
  private static let kerkesa: [String: Any] = [
    kSecClass as String: kSecClassGenericPassword,
    kSecAttrService as String: "gjithcka.porosia",
    kSecAttrAccount as String: "porosia",
    kSecAttrAccessGroup as String: "BZLY382S54.com.besnikbegunca.gjithcka.shared",
  ]

  static func lexo() -> Porosia? {
    var k = kerkesa
    k[kSecReturnData as String] = true
    var r: CFTypeRef?
    guard SecItemCopyMatching(k as CFDictionary, &r) == errSecSuccess, let d = r as? Data else { return nil }
    return try? JSONDecoder().decode(Porosia.self, from: d)
  }

  static func shkruaj(_ p: Porosia?) {
    SecItemDelete(kerkesa as CFDictionary)
    guard let p, let d = try? JSONEncoder().encode(p) else { return }
    var k = kerkesa
    k[kSecValueData as String] = d
    // Lexohet edhe kur telefoni është i kyçur.
    k[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    SecItemAdd(k as CFDictionary, nil)
  }
}
