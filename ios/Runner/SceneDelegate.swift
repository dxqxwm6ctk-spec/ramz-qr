import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {

}

/// يوصّل روابط ramz:// العادية (مثل ramz://scan من تطبيق Shortcuts أو من رابط) لـ Dart
/// على القناة "ramz/launch_links".
///
/// روابط الويدجت (اللي فيها ?homeWidget) ما بنلمسها: حزمة home_widget هي اللي بتلتقطها.
/// ديب لينك فلاتر نفسه مطفي (FlutterDeepLinkingEnabled = false في Info.plist) لأن التطبيق
/// ما فيه routes، فلو وصله ramz://scan كان رح يحاول يفتح route مش موجود.
final class RamzLaunchLinks: NSObject, FlutterPlugin, FlutterSceneLifeCycleDelegate {
  private static let channelName = "ramz/launch_links"

  private var channel: FlutterMethodChannel?
  private var initialLink: String?

  static func register(with registrar: FlutterPluginRegistrar) {
    let instance = RamzLaunchLinks()
    let channel = FlutterMethodChannel(name: channelName, binaryMessenger: registrar.messenger())
    instance.channel = channel
    registrar.addMethodCallDelegate(instance, channel: channel)
    registrar.addSceneDelegate(instance)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "getInitialLink":
      // نرجّعه مرة وحدة بس، عشان ما ينفتح المسح مرة ثانية لما يرجع Dart يسأل.
      result(initialLink)
      initialLink = nil
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // التطبيق كان مسكّر وانفتح من الرابط.
  func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions?
  ) -> Bool {
    guard let contexts = connectionOptions?.urlContexts,
      let url = contexts.map(\.url).first(where: RamzLaunchLinks.isPlainRamzLink)
    else {
      return false
    }
    initialLink = url.absoluteString
    return true
  }

  // التطبيق شغّال أو بالخلفية ووصله الرابط.
  func scene(_ scene: UIScene, openURLContexts urlContexts: Set<UIOpenURLContext>) -> Bool {
    guard let url = urlContexts.map(\.url).first(where: RamzLaunchLinks.isPlainRamzLink) else {
      return false
    }
    channel?.invokeMethod("onLink", arguments: url.absoluteString)
    return true
  }

  private static func isPlainRamzLink(_ url: URL) -> Bool {
    guard url.scheme?.lowercased() == "ramz" else { return false }
    let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
    return !items.contains(where: { $0.name == "homeWidget" })
  }
}
