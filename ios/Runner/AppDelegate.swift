import Flutter
import UIKit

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
  }
}
