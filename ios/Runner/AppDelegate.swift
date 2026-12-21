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

  // The app starts through a scene, so plugins register once Flutter has
  // created its engine.
  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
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
