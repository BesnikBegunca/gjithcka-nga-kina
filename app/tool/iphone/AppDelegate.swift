import ActivityKit
import Flutter
import UIKit
import UserNotifications
import WidgetKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let njoftimet = Njoftimet()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    let ok = super.application(application, didFinishLaunchingWithOptions: launchOptions)
    // Pas super, që prekja e njoftimit të vijë te ne edhe kur aplikacioni ishte i mbyllur.
    UNUserNotificationCenter.current().delegate = njoftimet
    if #available(iOS 16.2, *) { KartaKycur.degjo { [njoftimet] in njoftimet.fillimi($0) } }
    return ok
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    njoftimet.lidhu(engineBridge.applicationRegistrar.messenger())
  }

  override func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
    super.application(application, didRegisterForRemoteNotificationsWithDeviceToken: deviceToken)
    njoftimet.tokeni(deviceToken.hex)
  }

  override func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
    super.application(application, didFailToRegisterForRemoteNotificationsWithError: error)
    NSLog("Njoftimet: %@", error.localizedDescription)
  }
}

extension Data {
  var hex: String { map { String(format: "%02x", $0) }.joined() }
}

final class Njoftimet: NSObject, UNUserNotificationCenterDelegate {
  private var kanali: FlutterMethodChannel?
  private var token: String?
  private var tokeniFillimit: String?
  private var prekja: [String: Any]?

  func lidhu(_ m: FlutterBinaryMessenger) {
    let k = FlutterMethodChannel(name: "gjithcka/njoftimet", binaryMessenger: m)
    kanali = k
    k.setMethodCallHandler { [weak self] thirrja, pergjigja in
      let qendra = UNUserNotificationCenter.current()
      switch thirrja.method {
      case "gjendja":
        qendra.getNotificationSettings { s in
          DispatchQueue.main.async {
            switch s.authorizationStatus {
            case .notDetermined: pergjigja("papyetur")
            case .denied: pergjigja("ndaluar")
            default:
              UIApplication.shared.registerForRemoteNotifications()
              pergjigja("lejuar")
            }
          }
        }
      case "lejo":
        qendra.requestAuthorization(options: [.alert, .sound]) { po, _ in
          DispatchQueue.main.async {
            if po { UIApplication.shared.registerForRemoteNotifications() }
            pergjigja(po ? "lejuar" : "ndaluar")
          }
        }
      case "token": pergjigja(self?.tokenat)
      case "prekja":
        pergjigja(self?.prekja)
        self?.prekja = nil
      case "cilesimet":
        var adresa = UIApplication.openSettingsURLString
        if #available(iOS 16.0, *) { adresa = UIApplication.openNotificationSettingsURLString }
        if let u = URL(string: adresa) { UIApplication.shared.open(u) }
        pergjigja(nil)
      case "kerkesat":
        // Çelësat e kërkesave, që karta e hapur nga serveri të mund të rifreskohet.
        var c: [String: String] = [:]
        for x in (thirrja.arguments as? [[String: Any]]) ?? [] {
          if let nr = x["nr"] as? Int, let k = x["celesi"] as? String { c[String(nr)] = k }
        }
        UserDefaults.standard.set(c, forKey: "celesat")
        pergjigja(nil)
      case "porosia":
        let p = (thirrja.arguments as? String).flatMap { try? JSONDecoder().decode(Porosia.self, from: Data($0.utf8)) }
        if p != Depo.lexo() {
          Depo.shkruaj(p)
          WidgetCenter.shared.reloadAllTimelines()
        }
        if #available(iOS 16.2, *) { KartaKycur.ndrysho(p) }
        pergjigja(nil)
      default: pergjigja(FlutterMethodNotImplemented)
      }
    }
  }

  private var tokenat: [String: String] { ["token": token ?? "", "fillimi": tokeniFillimit ?? ""] }

  func tokeni(_ t: String) {
    token = t
    kanali?.invokeMethod("token", arguments: tokenat)
  }

  func fillimi(_ t: String) {
    DispatchQueue.main.async {
      self.tokeniFillimit = t
      self.kanali?.invokeMethod("token", arguments: self.tokenat)
    }
  }

  func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
    // Aplikacioni është i hapur: rifreskohet edhe lista.
    kanali?.invokeMethod("erdhi", arguments: nil)
    if #available(iOS 14.0, *) { completionHandler([.banner, .list, .sound]) } else { completionHandler([.alert, .sound]) }
  }

  func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
    let info = response.notification.request.content.userInfo
    var d: [String: Any] = ["lloji": info["lloji"] as? String ?? ""]
    if let nr = info["nr"] as? Int { d["nr"] = nr }
    // Dart e merr me "prekja"; nëse ende s'është ndezur, e pret këtu.
    prekja = d
    kanali?.invokeMethod("prekje", arguments: nil)
    completionHandler()
  }
}

/// Karta e madhe në ekranin e kyçur dhe Dynamic Island. iOS e mban deri 8 orë aktive (12 në ekran të kyçur),
/// prandaj hapet prapë kur hapet aplikacioni ose, nga iOS 17.2, kur serveri njofton hapin e ri.
@available(iOS 16.2, *)
enum KartaKycur {
  private static var ndiqen = Set<String>()

  static func degjo(_ fillimi: @escaping (String) -> Void) {
    for a in Activity<PorosiaAttributes>.activities { ndiq(a) }
    Task { for await a in Activity<PorosiaAttributes>.activityUpdates { ndiq(a) } }
    if #available(iOS 17.2, *) {
      Task { for await t in Activity<PorosiaAttributes>.pushToStartTokenUpdates { fillimi(t.hex) } }
    }
  }

  /// E dërgon te serveri adresën e kartës, që të lëvizë edhe me aplikacionin e mbyllur.
  private static func ndiq(_ a: Activity<PorosiaAttributes>) {
    DispatchQueue.main.async {
      guard ndiqen.insert(a.id).inserted else { return }
      Task {
        for await t in a.pushTokenUpdates {
          let nr = a.attributes.nr
          guard let c = (UserDefaults.standard.dictionary(forKey: "celesat") as? [String: String])?[String(nr)],
            let r = Serveri.kerkesa("/kerkesat/\(nr)/karta", celesi: c, trupi: ["token": t.hex])
          else { continue }
          _ = try? await URLSession.shared.data(for: r)
        }
      }
    }
  }

  static func ndrysho(_ p: Porosia?) {
    let l = Activity<PorosiaAttributes>.activities
    for a in l where p == nil || a.attributes.nr != p?.nr { Task { await a.end(nil, dismissalPolicy: .immediate) } }
    guard let p else { return }
    let neser = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: Date()))
    let gj = ActivityContent(state: PorosiaAttributes.ContentState(hapi: p.hapi, arrin: p.arrin), staleDate: neser)
    if let a = l.first(where: { $0.attributes.nr == p.nr && ($0.activityState == .active || $0.activityState == .stale) }) {
      Task {
        if p.hapi >= Porosia.fundi { await a.end(gj, dismissalPolicy: .default) } else if a.content.state != gj.state { await a.update(gj) }
      }
      return
    }
    // Nëse klienti e hoqi vetë, nuk ia kthejmë të njëjtën ditë pa ndonjë ndryshim.
    let d = UserDefaults.standard, shenja = "\(p.nr)-\(p.hapi)-\(p.arrin)"
    if d.string(forKey: "karta") == shenja, Date().timeIntervalSince1970 - d.double(forKey: "karta_koha") < 14 * 3600 { return }
    guard ActivityAuthorizationInfo().areActivitiesEnabled, p.hapi < Porosia.fundi else { return }
    do {
      let a = try Activity.request(attributes: PorosiaAttributes(nr: p.nr, titulli: p.titulli), content: gj, pushType: Serveri.adresa.isEmpty ? nil : .token)
      ndiq(a)
      d.set(shenja, forKey: "karta")
      d.set(Date().timeIntervalSince1970, forKey: "karta_koha")
    } catch {
      NSLog("Karta: %@", error.localizedDescription)
    }
  }
}
