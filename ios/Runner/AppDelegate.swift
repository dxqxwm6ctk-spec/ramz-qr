import Flutter
import NetworkExtension
import UIKit
import WidgetKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    // روابط ramz:// العادية (غير روابط الويدجت). الكلاس موجود في SceneDelegate.swift.
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "RamzLaunchLinks") {
      RamzLaunchLinks.register(with: registrar)
    }
    // "اتصل بالشبكة" من رمز واي فاي.
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "RamzWifi") {
      RamzWifi.register(with: registrar)
    }
    // معاينات برو: نعرف بالسكرين شوت وتسجيل الشاشة.
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "RamzCapture") {
      RamzCapture.register(with: registrar)
    }
    // ويدجت "رمزي": رمز بيختاره المستخدم عالشاشة الرئيسية.
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "RamzCodeWidget") {
      RamzCodeWidget.register(with: registrar)
    }
  }
}

/// انضمام لشبكة واي فاي على القناة "ramz/wifi" (الجانب الثاني في lib/native/wifi_join.dart).
///
/// بيستعمل NEHotspotConfiguration: iOS بيعرض نافذة "Join" للمستخدم.
/// بيحتاج صلاحية com.apple.developer.networking.HotspotConfiguration (Runner.entitlements).
/// النتيجة لـ Dart: ["status": joined|cancelled|invalid|fallback, "detail": نص].
final class RamzWifi: NSObject, FlutterPlugin {
  private static let channelName = "ramz/wifi"

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: channelName, binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(RamzWifi(), channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "join":
      join(call.arguments as? [String: Any] ?? [:], result: result)
    case "openSettings":
      // Apple ما بتسمح نفتح صفحة الواي فاي نفسها؛ هاي بتفتح إعدادات التطبيق.
      // (Dart ما بيناديها على iOS أصلًا.)
      DispatchQueue.main.async {
        guard let url = URL(string: UIApplication.openSettingsURLString) else {
          result(false)
          return
        }
        UIApplication.shared.open(url, options: [:]) { opened in
          result(opened)
        }
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func join(_ args: [String: Any], result: @escaping FlutterResult) {
    let ssid = args["ssid"] as? String ?? ""
    let password = args["password"] as? String ?? ""
    let security = (args["security"] as? String ?? "WPA").uppercased()
    let hidden = args["hidden"] as? Bool ?? false

    if ssid.isEmpty {
      result(RamzWifi.status("invalid", "empty ssid"))
      return
    }

    let config: NEHotspotConfiguration
    switch security {
    case "NOPASS":
      config = NEHotspotConfiguration(ssid: ssid)
    case "WEP":
      config = NEHotspotConfiguration(ssid: ssid, passphrase: password, isWEP: true)
    default:
      config = NEHotspotConfiguration(ssid: ssid, passphrase: password, isWEP: false)
    }
    // نحفظها بالجهاز (مش بس وقت ما التطبيق مفتوح).
    config.joinOnce = false
    config.hidden = hidden

    NEHotspotConfigurationManager.shared.apply(config) { error in
      let reply = RamzWifi.statusFor(error)
      DispatchQueue.main.async {
        result(reply)
      }
    }
  }

  private static func statusFor(_ error: Error?) -> [String: Any] {
    guard let error = error else {
      return status("joined", nil)
    }
    let nsError = error as NSError
    guard nsError.domain == NEHotspotConfigurationErrorDomain,
      let code = NEHotspotConfigurationError(rawValue: nsError.code)
    else {
      return status("fallback", "\(nsError.domain) \(nsError.code)")
    }
    switch code {
    case .alreadyAssociated:
      // متصلين عليها أصلًا.
      return status("joined", "already associated")
    case .userDenied:
      return status("cancelled", "user denied")
    case .invalid, .invalidSSID, .invalidWPAPassphrase, .invalidWEPPassphrase,
      .invalidEAPSettings, .invalidHS20Settings, .invalidHS20DomainName, .invalidSSIDPrefix:
      return status("invalid", "code \(nsError.code)")
    default:
      // internal / pending / systemConfiguration / unknown / أي كود جديد…
      // (internal كمان بيطلع إذا الصلاحية مش موجودة بالتوقيع.)
      return status("fallback", "code \(nsError.code)")
    }
  }

  private static func status(_ status: String, _ detail: String?) -> [String: Any] {
    var map: [String: Any] = ["status": status]
    if let detail = detail {
      map["detail"] = detail
    }
    return map
  }
}

/// لقطات الشاشة وتسجيلها على القناة "ramz/capture" (الجانب الثاني في lib/native/capture_guard.dart).
///
/// iOS ما بيسمح نمنع السكرين شوت، فبنبلّغ Dart بعد ما ينعمل ("screenshot")
/// عشان يعرض رسالة برو، وبنبلّغه لما الشاشة تنسجّل أو تنعكس ("captured").
final class RamzCapture: NSObject, FlutterPlugin {
  private static let channelName = "ramz/capture"
  private let channel: FlutterMethodChannel

  init(channel: FlutterMethodChannel) {
    self.channel = channel
    super.init()
    let center = NotificationCenter.default
    center.addObserver(
      self, selector: #selector(didTakeScreenshot),
      name: UIApplication.userDidTakeScreenshotNotification, object: nil)
    center.addObserver(
      self, selector: #selector(captureChanged),
      name: UIScreen.capturedDidChangeNotification, object: nil)
  }

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: channelName, binaryMessenger: registrar.messenger())
    let instance = RamzCapture(channel: channel)
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "isCaptured":
      result(RamzCapture.isCaptured())
    case "setSecure":
      // أندرويد بس.
      result(true)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private static func isCaptured() -> Bool {
    for scene in UIApplication.shared.connectedScenes {
      if let s = scene as? UIWindowScene, s.screen.isCaptured { return true }
    }
    return false
  }

  @objc private func didTakeScreenshot() {
    DispatchQueue.main.async { self.channel.invokeMethod("screenshot", arguments: nil) }
  }

  @objc private func captureChanged() {
    DispatchQueue.main.async {
      self.channel.invokeMethod("captured", arguments: RamzCapture.isCaptured())
    }
  }
}

/// ويدجت "رمزي" على القناة "ramz/code_widget" (الجانب الثاني في lib/native/code_widget.dart).
///
/// ما في App Group: الصورة والعنوان بينحفظوا بعنصر Keychain بمجموعة مشتركة
/// (keychain-access-groups بـ Runner.entitlements و ScanWidget.entitlements)،
/// وإضافة الويدجت بتقرأه. هاي المجموعة ما بتحتاج تسجيل ببوابة آبل.
final class RamzCodeWidget: NSObject, FlutterPlugin {
  private static let channelName = "ramz/code_widget"

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: channelName, binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(RamzCodeWidget(), channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "save":
      let args = call.arguments as? [String: Any] ?? [:]
      guard let png = (args["png"] as? FlutterStandardTypedData)?.data else {
        result(false)
        return
      }
      let payload: [String: Any] = [
        "png": png,
        "title": args["title"] as? String ?? "",
        "id": args["id"] as? String ?? "",
      ]
      guard
        let blob = try? PropertyListSerialization.data(
          fromPropertyList: payload, format: .binary, options: 0)
      else {
        result(false)
        return
      }
      let ok = RamzSharedKeychain.write(blob)
      if #available(iOS 14.0, *) {
        WidgetCenter.shared.reloadTimelines(ofKind: "CodeWidget")
      }
      result(ok)
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}

/// عنصر Keychain وحيد بيتشارك مع الويدجت. بدون kSecAttrAccessGroup بينحفظ بأول
/// مجموعة بـ keychain-access-groups (المشتركة)، والويدجت بيدوّر بكل مجموعاته.
enum RamzSharedKeychain {
  static let service = "com.alhasan.ramz.widget"
  static let account = "code_widget"

  static func write(_ data: Data) -> Bool {
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecAttrAccount as String: account,
    ]
    SecItemDelete(query as CFDictionary)
    var add = query
    add[kSecValueData as String] = data
    add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
    return SecItemAdd(add as CFDictionary, nil) == errSecSuccess
  }
}
