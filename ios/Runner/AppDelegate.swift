import AVFoundation
import CoreNFC
import Flutter
import NetworkExtension
import UIKit
import Vision
import WatchConnectivity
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
    // الرمز المتحرك للستوري: فيديو MP4 من إطارات بيرسمها Dart.
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "RamzVideo") {
      RamzVideo.register(with: registrar)
    }
    // الكتابة على ستيكرات NFC.
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "RamzNfc") {
      RamzNfc.register(with: registrar)
    }
    // نسخ النص من الصور (Vision، على الجهاز).
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "RamzOcr") {
      RamzOcr.register(with: registrar)
    }
    // رموزك على Apple Watch.
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "RamzWatch") {
      RamzWatch.register(with: registrar)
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

/// فيديو MP4 (H.264) من إطارات RGBA على القناة "ramz/video"
/// (الجانب الثاني في lib/data/animated_export.dart).
///
/// start {path, width, height, fps} ← frame (بايتات RGBA) × عدد الإطارات ← finish.
/// كله على الجهاز (AVAssetWriter)، بدون إنترنت.
final class RamzVideo: NSObject, FlutterPlugin {
  private static let channelName = "ramz/video"
  private let queue = DispatchQueue(label: "ramz.video")

  private var writer: AVAssetWriter?
  private var input: AVAssetWriterInput?
  private var adaptor: AVAssetWriterInputPixelBufferAdaptor?
  private var width = 0
  private var height = 0
  private var fps: Int32 = 24
  private var frameIndex: Int64 = 0

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: channelName, binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(RamzVideo(), channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "start":
      let args = call.arguments as? [String: Any] ?? [:]
      queue.async {
        let r = self.start(args)
        DispatchQueue.main.async { result(r) }
      }
    case "frame":
      guard let data = call.arguments as? FlutterStandardTypedData else {
        result(FlutterError(code: "args", message: "frame bytes", details: nil))
        return
      }
      queue.async {
        let r = self.append(data.data)
        DispatchQueue.main.async { result(r) }
      }
    case "finish":
      queue.async {
        self.finish { r in DispatchQueue.main.async { result(r) } }
      }
    case "cancel":
      queue.async {
        self.cancel()
        DispatchQueue.main.async { result(nil) }
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func start(_ args: [String: Any]) -> Any? {
    cancel()
    guard let path = args["path"] as? String,
      let w = args["width"] as? Int, let h = args["height"] as? Int, w > 0, h > 0
    else {
      return FlutterError(code: "args", message: "path/width/height", details: nil)
    }
    let url = URL(fileURLWithPath: path)
    try? FileManager.default.removeItem(at: url)
    do {
      let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
      let settings: [String: Any] = [
        AVVideoCodecKey: AVVideoCodecType.h264,
        AVVideoWidthKey: w,
        AVVideoHeightKey: h,
        AVVideoCompressionPropertiesKey: [
          AVVideoAverageBitRateKey: 4_000_000,
          AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
        ],
      ]
      let input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
      input.expectsMediaDataInRealTime = false
      let adaptor = AVAssetWriterInputPixelBufferAdaptor(
        assetWriterInput: input,
        sourcePixelBufferAttributes: [
          kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
          kCVPixelBufferWidthKey as String: w,
          kCVPixelBufferHeightKey as String: h,
        ])
      guard writer.canAdd(input) else {
        return FlutterError(code: "writer", message: "can't add input", details: nil)
      }
      writer.add(input)
      guard writer.startWriting() else {
        return FlutterError(
          code: "writer", message: writer.error?.localizedDescription, details: nil)
      }
      writer.startSession(atSourceTime: .zero)
      self.writer = writer
      self.input = input
      self.adaptor = adaptor
      self.width = w
      self.height = h
      self.fps = Int32((args["fps"] as? Int) ?? 24)
      self.frameIndex = 0
      return nil
    } catch {
      return FlutterError(code: "writer", message: error.localizedDescription, details: nil)
    }
  }

  private func append(_ rgba: Data) -> Any? {
    guard let input = input, let adaptor = adaptor, let writer = writer,
      writer.status == .writing
    else {
      return FlutterError(code: "state", message: "not started", details: nil)
    }
    guard rgba.count >= width * height * 4 else {
      return FlutterError(code: "args", message: "short frame", details: nil)
    }
    var waited = 0
    while !input.isReadyForMoreMediaData && waited < 400 {
      usleep(5000)
      waited += 1
    }
    var buffer: CVPixelBuffer?
    if let pool = adaptor.pixelBufferPool {
      CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer)
    }
    if buffer == nil {
      CVPixelBufferCreate(
        nil, width, height, kCVPixelFormatType_32BGRA,
        [kCVPixelBufferIOSurfacePropertiesKey as String: [:]] as CFDictionary, &buffer)
    }
    guard let pb = buffer else {
      return FlutterError(code: "buffer", message: "no pixel buffer", details: nil)
    }
    CVPixelBufferLockBaseAddress(pb, [])
    if let base = CVPixelBufferGetBaseAddress(pb) {
      let dstStride = CVPixelBufferGetBytesPerRow(pb)
      let dst = base.assumingMemoryBound(to: UInt8.self)
      rgba.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
        guard let src = raw.baseAddress?.assumingMemoryBound(to: UInt8.self) else { return }
        let w = width
        for y in 0..<height {
          let s = src + y * w * 4
          let d = dst + y * dstStride
          for x in 0..<w {
            let i = x * 4
            d[i] = s[i + 2]  // B
            d[i + 1] = s[i + 1]  // G
            d[i + 2] = s[i]  // R
            d[i + 3] = 255
          }
        }
      }
    }
    CVPixelBufferUnlockBaseAddress(pb, [])
    let time = CMTime(value: frameIndex, timescale: fps)
    guard adaptor.append(pb, withPresentationTime: time) else {
      return FlutterError(
        code: "append", message: writer.error?.localizedDescription, details: nil)
    }
    frameIndex += 1
    return nil
  }

  private func finish(_ done: @escaping (Any?) -> Void) {
    guard let writer = writer, let input = input else {
      done(FlutterError(code: "state", message: "not started", details: nil))
      return
    }
    input.markAsFinished()
    writer.endSession(atSourceTime: CMTime(value: frameIndex, timescale: fps))
    writer.finishWriting {
      let ok = writer.status == .completed
      let message = writer.error?.localizedDescription
      self.queue.async {
        self.writer = nil
        self.input = nil
        self.adaptor = nil
        done(ok ? nil : FlutterError(code: "finish", message: message, details: nil))
      }
    }
  }

  private func cancel() {
    if let writer = writer, writer.status == .writing {
      writer.cancelWriting()
    }
    writer = nil
    input = nil
    adaptor = nil
  }
}


// MARK: - NFC

/// الكتابة على ستيكر NFC على القناة "ramz/nfc" (الجانب الثاني lib/native/nfc_writer.dart).
/// النظام بيعرض نافذة "قرّب الستيكر"؛ النصوص بتيجي من Dart بلغة التطبيق.
/// النتائج: ok, cancelled, unavailable, readonly, too_small, unsupported, error.
final class RamzNfc: NSObject, FlutterPlugin, NFCNDEFReaderSessionDelegate {
  private var session: NFCNDEFReaderSession?
  private var message: NFCNDEFMessage?
  private var pending: FlutterResult?
  private var texts: [String: String] = [:]

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "ramz/nfc", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(RamzNfc(), channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "status":
      result(NFCNDEFReaderSession.readingAvailable ? "ready" : "unavailable")
    case "write":
      guard NFCNDEFReaderSession.readingAvailable else {
        result("unavailable")
        return
      }
      let args = call.arguments as? [String: Any] ?? [:]
      texts = args.compactMapValues { $0 as? String }
      var payload: NFCNDEFPayload?
      if let uri = args["uri"] as? String {
        payload = NFCNDEFPayload.wellKnownTypeURIPayload(string: uri)
      } else if let text = args["text"] as? String {
        let lang = (args["lang"] as? String) ?? "en"
        payload = NFCNDEFPayload.wellKnownTypeTextPayload(
          string: text, locale: Locale(identifier: lang))
      }
      guard let p = payload else {
        result(FlutterError(code: "args", message: "uri or text needed", details: nil))
        return
      }
      // أي كتابة قديمة لسا مستنية بتنلغي.
      if let old = session {
        old.invalidate()
        finish("cancelled", for: old)
      }
      let s = NFCNDEFReaderSession(delegate: self, queue: nil, invalidateAfterFirstRead: false)
      s.alertMessage = texts["prompt"] ?? ""
      message = NFCNDEFMessage(records: [p])
      pending = result
      session = s
      s.begin()
    case "cancel":
      if let old = session {
        old.invalidate()
        finish("cancelled", for: old)
      }
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// بنرجّع النتيجة مرة وحدة بس، وبس للجلسة الحالية (جلسة قديمة بتتسكّر
  /// متأخر ما بتلغي الكتابة الجديدة).
  private func finish(_ outcome: String, for s: NFCNDEFReaderSession) {
    let run = {
      guard s === self.session, let r = self.pending else { return }
      self.pending = nil
      self.message = nil
      self.session = nil
      r(outcome)
    }
    if Thread.isMainThread { run() } else { DispatchQueue.main.async(execute: run) }
  }

  private func fail(_ session: NFCNDEFReaderSession, _ text: String?, _ outcome: String) {
    finish(outcome, for: session)
    session.invalidate(errorMessage: text ?? "")
  }

  func readerSession(_ session: NFCNDEFReaderSession, didInvalidateWithError error: Error) {
    // لما نسكّرها إحنا بعد النجاح، pending بيكون فاضي فما بيصير شي.
    let code = (error as? NFCReaderError)?.code
    switch code {
    case .readerSessionInvalidationErrorUserCanceled?,
      .readerSessionInvalidationErrorSessionTimeout?,
      .readerSessionInvalidationErrorFirstNDEFTagRead?:
      finish("cancelled", for: session)
    default:
      finish("error", for: session)
    }
  }

  func readerSession(_ session: NFCNDEFReaderSession, didDetectNDEFs messages: [NFCNDEFMessage]) {}

  func readerSession(_ session: NFCNDEFReaderSession, didDetect tags: [NFCNDEFTag]) {
    guard let msg = message else { return }
    if tags.count > 1 {
      // أكثر من ستيكر قريب: بنستنى شوي ونرجع ندوّر.
      DispatchQueue.global().asyncAfter(deadline: .now() + 0.5) {
        session.restartPolling()
      }
      return
    }
    guard let tag = tags.first else { return }
    session.connect(to: tag) { error in
      if error != nil {
        self.fail(session, self.texts["failed"], "error")
        return
      }
      tag.queryNDEFStatus { status, capacity, error in
        if error != nil {
          self.fail(session, self.texts["failed"], "error")
          return
        }
        switch status {
        case .notSupported:
          self.fail(session, self.texts["failed"], "unsupported")
        case .readOnly:
          self.fail(session, self.texts["readOnly"], "readonly")
        case .readWrite:
          if capacity < msg.length {
            self.fail(session, self.texts["tooSmall"], "too_small")
            return
          }
          tag.writeNDEF(msg) { error in
            if error != nil {
              self.fail(session, self.texts["failed"], "error")
            } else {
              session.alertMessage = self.texts["done"] ?? ""
              self.finish("ok", for: session)
              session.invalidate()
            }
          }
        @unknown default:
          self.fail(session, self.texts["failed"], "error")
        }
      }
    }
  }
}

// MARK: - النص من الصور

/// قراءة النص من صورة على القناة "ramz/ocr" (Vision، على الجهاز بدون نت).
/// بيرجّع {text, arabic}: arabic يعني الجهاز بيقرا عربي (iOS 17+ عادةً).
final class RamzOcr: NSObject, FlutterPlugin {
  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "ramz/ocr", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(RamzOcr(), channel: channel)
  }

  /// اللغات اللي بيعرفها Vision على هالجهاز.
  static func supported() -> [String] {
    let req = VNRecognizeTextRequest()
    req.recognitionLevel = .accurate
    return (try? req.supportedRecognitionLanguages()) ?? []
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "languages":
      result(RamzOcr.supported())
    case "recognize":
      let args = call.arguments as? [String: Any] ?? [:]
      guard let path = args["path"] as? String,
        let image = UIImage(contentsOfFile: path)?.cgImage
      else {
        result(FlutterError(code: "args", message: "image", details: nil))
        return
      }
      let arabicFirst = args["arabicFirst"] as? Bool ?? true
      let orientation = UIImage(contentsOfFile: path)?.imageOrientation ?? .up
      DispatchQueue.global(qos: .userInitiated).async {
        let supported = RamzOcr.supported()
        let arabic = supported.first { $0.lowercased().hasPrefix("ar") }
        var langs: [String] = []
        if let a = arabic { langs.append(a) }
        langs.append(supported.first { $0.hasPrefix("en") } ?? "en-US")
        if !arabicFirst { langs.reverse() }
        let req = VNRecognizeTextRequest()
        req.recognitionLevel = .accurate
        req.usesLanguageCorrection = true
        req.recognitionLanguages = langs
        if #available(iOS 16.0, *) {
          req.automaticallyDetectsLanguage = true
        }
        let handler = VNImageRequestHandler(
          cgImage: image, orientation: CGImagePropertyOrientation(orientation), options: [:])
        do {
          try handler.perform([req])
          let lines = (req.results ?? []).compactMap { $0.topCandidates(1).first?.string }
          let text = lines.joined(separator: "\n")
          DispatchQueue.main.async {
            result(["text": text, "arabic": arabic != nil])
          }
        } catch {
          DispatchQueue.main.async {
            result(FlutterError(code: "vision", message: error.localizedDescription, details: nil))
          }
        }
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}

extension CGImagePropertyOrientation {
  init(_ o: UIImage.Orientation) {
    switch o {
    case .up: self = .up
    case .down: self = .down
    case .left: self = .left
    case .right: self = .right
    case .upMirrored: self = .upMirrored
    case .downMirrored: self = .downMirrored
    case .leftMirrored: self = .leftMirrored
    case .rightMirrored: self = .rightMirrored
    @unknown default: self = .up
    }
  }
}

// MARK: - Apple Watch

/// رموزك على الساعة: بنبعت الصور الصغيرة بـ applicationContext (الساعة بتحفظ
/// آخر نسخة حتى لو الآيفون بعيد). الجانب الثاني lib/native/watch_sync.dart
/// وتطبيق الساعة ios/RamzWatch.
final class RamzWatch: NSObject, FlutterPlugin, WCSessionDelegate {
  static let shared = RamzWatch()

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "ramz/watch", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(shared, channel: channel)
    shared.activate()
  }

  private func activate() {
    guard WCSession.isSupported() else { return }
    let s = WCSession.default
    if s.delegate == nil { s.delegate = self }
    if s.activationState != .activated { s.activate() }
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "status":
      guard WCSession.isSupported() else {
        result(["supported": false, "paired": false, "installed": false])
        return
      }
      let s = WCSession.default
      result([
        "supported": true,
        "paired": s.isPaired,
        "installed": s.isWatchAppInstalled,
      ])
    case "sync":
      guard WCSession.isSupported(), WCSession.default.activationState == .activated else {
        result(false)
        return
      }
      let args = call.arguments as? [String: Any] ?? [:]
      let raw = args["codes"] as? [[String: Any]] ?? []
      let codes: [[String: Any]] = raw.compactMap { c in
        guard let png = c["png"] as? FlutterStandardTypedData else { return nil }
        return [
          "id": c["id"] as? String ?? UUID().uuidString,
          "title": c["title"] as? String ?? "",
          "linear": c["linear"] as? Bool ?? false,
          "png": png.data,
        ]
      }
      do {
        try WCSession.default.updateApplicationContext([
          "codes": codes,
          "at": Date().timeIntervalSince1970,
        ])
        result(true)
      } catch {
        result(false)
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  func session(
    _ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState,
    error: Error?
  ) {}
  func sessionDidBecomeInactive(_ session: WCSession) {}
  func sessionDidDeactivate(_ session: WCSession) { session.activate() }
}
