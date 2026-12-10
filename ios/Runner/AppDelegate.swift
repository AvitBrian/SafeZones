import Flutter
import UIKit
import GoogleMaps

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // The Google Maps key is optional. Without it the app uses
    // OpenStreetMap and never creates a Google map.
    if let apiKey = googleMapsKey(), !apiKey.isEmpty {
      let accepted = GMSServices.provideAPIKey(apiKey)
      debugLog("Google Maps key accepted by the SDK: \(accepted)")
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  // iOS now starts the app through a scene, so plugins register here,
  // once Flutter has created its engine.
  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "SafeZonesBadges")
    else { return }
    FlutterMethodChannel(name: "safezones/badges", binaryMessenger: registrar.messenger())
      .setMethodCallHandler { [weak self] call, result in
        guard call.method == "badge", let args = call.arguments as? [String: Any] else {
          result(FlutterMethodNotImplemented)
          return
        }
        result(self?.badge(args))
      }
  }

  /// A round map badge: an SF Symbol on a coloured disc with a white rim,
  /// as PNG data. The first of `names` this iOS version has is used.
  private func badge(_ args: [String: Any]) -> FlutterStandardTypedData? {
    guard let names = args["names"] as? [String],
          let size = args["size"] as? Double,
          let background = args["background"] as? Int,
          let foreground = args["foreground"] as? Int else { return nil }
    let side = CGFloat(size)
    let config = UIImage.SymbolConfiguration(pointSize: side * 0.4, weight: .semibold)
    guard let symbol = names.lazy
      .compactMap({ UIImage(systemName: $0, withConfiguration: config) }).first
    else { return nil }
    let format = UIGraphicsImageRendererFormat()
    format.scale = 3
    let image = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format)
      .image { _ in
        let rim = side / 16
        UIColor.white.setFill()
        UIBezierPath(ovalIn: CGRect(x: 0, y: 0, width: side, height: side)).fill()
        color(background).setFill()
        UIBezierPath(ovalIn: CGRect(x: rim, y: rim, width: side - 2 * rim, height: side - 2 * rim))
          .fill()
        let icon = symbol.withTintColor(color(foreground), renderingMode: .alwaysOriginal)
        icon.draw(in: CGRect(x: (side - icon.size.width) / 2, y: (side - icon.size.height) / 2,
                             width: icon.size.width, height: icon.size.height))
      }
    return image.pngData().map { FlutterStandardTypedData(bytes: $0) }
  }

  private func color(_ argb: Int) -> UIColor {
    UIColor(red: CGFloat((argb >> 16) & 0xFF) / 255, green: CGFloat((argb >> 8) & 0xFF) / 255,
            blue: CGFloat(argb & 0xFF) / 255, alpha: CGFloat((argb >> 24) & 0xFF) / 255)
  }

  /// GOOGLE_MAPS_IOS_API_KEY, else GOOGLE_MAPS_API_KEY, from config/keys.json,
  /// which Flutter passes to the build as base64 entries in DART_DEFINES;
  /// otherwise MAPS_API_KEY from ios/Flutter/Keys.xcconfig. All reach the app
  /// through Info.plist. A key restricted to iOS apps cannot also serve
  /// Android, hence the separate iOS entry.
  private func googleMapsKey() -> String? {
    let defines = dartDefines()
    for name in ["GOOGLE_MAPS_IOS_API_KEY", "GOOGLE_MAPS_API_KEY"] {
      if let key = defines[name], !key.isEmpty {
        debugLog("Google Maps key from \(name) (\(key.count) characters)")
        return key
      }
    }
    let key = (Bundle.main.object(forInfoDictionaryKey: "GMSApiKey") as? String)?
      .trimmingCharacters(in: .whitespacesAndNewlines)
    debugLog("Google Maps key from GMSApiKey (\(key?.count ?? 0) characters)")
    return key
  }

  /// The dart defines in Info.plist as name to trimmed value.
  private func dartDefines() -> [String: String] {
    var result: [String: String] = [:]
    guard let encoded = Bundle.main.object(forInfoDictionaryKey: "DartDefines") as? String
    else { return result }
    for item in encoded.split(separator: ",") {
      guard let data = Data(base64Encoded: String(item)),
            let pair = String(data: data, encoding: .utf8),
            let equals = pair.firstIndex(of: "=") else { continue }
      result[String(pair[..<equals])] = String(pair[pair.index(after: equals)...])
        .trimmingCharacters(in: .whitespacesAndNewlines)
    }
    return result
  }

  /// Says where the key came from and its length, never the key itself.
  private func debugLog(_ message: String) {
    NSLog("SafeZones: %@", message)
  }
}
