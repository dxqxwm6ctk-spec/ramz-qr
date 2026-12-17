// ويدجت "امسح" لتطبيق رَمز.
// ويدجت ثابت (ما بيقرأ أي بيانات من التطبيق، فما بيحتاج App Group):
// الضغط عليه بيفتح التطبيق على رابط ramz://scan?homeWidget
// والـ query item اسمه homeWidget هو اللي بخلّي حزمة home_widget تلتقط الرابط
// وتوصّله لـ Dart (HomeWidget.widgetClicked / initiallyLaunchedFromHomeWidget).

import SwiftUI
import WidgetKit

// MARK: - الألوان والرابط

private let ramzBackground = Color(red: 11.0 / 255.0, green: 14.0 / 255.0, blue: 18.0 / 255.0)  // #0B0E12
private let ramzLime = Color(red: 200.0 / 255.0, green: 242.0 / 255.0, blue: 60.0 / 255.0)  // #C8F23C
private let scanURL = URL(string: "ramz://scan?homeWidget")!

// MARK: - النصوص (عربي هو الأساس، إنجليزي إذا لغة الجهاز إنجليزي، مثل أندرويد)

private enum ScanStrings {
  static var isEnglish: Bool {
    let language = (Locale.preferredLanguages.first ?? "ar").lowercased()
    return language.hasPrefix("en")
  }

  static var scan: String { isEnglish ? "Scan" : "امسح" }
  static var appName: String { isEnglish ? "Ramz" : "رَمز" }
  static var scanCode: String { isEnglish ? "Scan a code" : "امسح رمز" }
  static var galleryName: String { isEnglish ? "Scan" : "مسح" }
  static var galleryDescription: String {
    isEnglish
      ? "Opens Ramz straight to the camera to scan a code."
      : "يفتح رَمز على الكاميرا مباشرة حتى تمسح رمز."
  }
}

// MARK: - الـ Timeline (مدخل واحد، ما في تحديثات)

struct ScanEntry: TimelineEntry {
  let date: Date
}

struct ScanProvider: TimelineProvider {
  func placeholder(in context: Context) -> ScanEntry {
    ScanEntry(date: Date())
  }

  func getSnapshot(in context: Context, completion: @escaping (ScanEntry) -> Void) {
    completion(ScanEntry(date: Date()))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<ScanEntry>) -> Void) {
    completion(Timeline(entries: [ScanEntry(date: Date())], policy: .never))
  }
}

// MARK: - الخلفية (containerBackground على iOS 17 وأحدث)

extension View {
  @ViewBuilder
  fileprivate func scanWidgetBackground<Background: View>(_ background: Background) -> some View {
    if #available(iOS 17.0, *) {
      self.containerBackground(for: .widget) { background }
    } else {
      self.background(background)
    }
  }
}

// MARK: - الواجهات

/// الشاشة الرئيسية: مربع ليموني فيه رمز المسح، وتحته كلمة "امسح".
struct ScanSmallView: View {
  var body: some View {
    VStack(spacing: 10) {
      ZStack {
        RoundedRectangle(cornerRadius: 22, style: .continuous)
          .fill(ramzLime)
        Image(systemName: "qrcode.viewfinder")
          .font(.system(size: 40, weight: .semibold))
          .foregroundColor(ramzBackground)
      }
      .frame(width: 76, height: 76)
      .accessibilityHidden(true)

      Text(ScanStrings.scan)
        .font(.system(size: 17, weight: .bold, design: .rounded))
        .foregroundColor(.white)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .accessibilityElement(children: .combine)
    .accessibilityLabel(ScanStrings.scanCode)
    .widgetURL(scanURL)
    .scanWidgetBackground(ramzBackground)
  }
}

/// شاشة القفل: دائرة.
@available(iOS 16.0, *)
struct ScanCircularView: View {
  var body: some View {
    ZStack {
      AccessoryWidgetBackground()
      Image(systemName: "qrcode.viewfinder")
        .font(.system(size: 24, weight: .semibold))
        .widgetAccentable()
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(ScanStrings.scanCode)
    .widgetURL(scanURL)
    .scanWidgetBackground(Color.clear)
  }
}

/// شاشة القفل: مستطيل.
@available(iOS 16.0, *)
struct ScanRectangularView: View {
  var body: some View {
    HStack(spacing: 8) {
      Image(systemName: "qrcode.viewfinder")
        .font(.system(size: 26, weight: .semibold))
        .widgetAccentable()
      VStack(alignment: .leading, spacing: 2) {
        Text(ScanStrings.appName)
          .font(.headline)
          .widgetAccentable()
          .lineLimit(1)
        Text(ScanStrings.scanCode)
          .font(.caption)
          .lineLimit(1)
      }
      Spacer(minLength: 0)
    }
    .accessibilityElement(children: .combine)
    .widgetURL(scanURL)
    .scanWidgetBackground(Color.clear)
  }
}

struct ScanWidgetEntryView: View {
  @Environment(\.widgetFamily) private var family
  var entry: ScanProvider.Entry

  var body: some View {
    if #available(iOS 16.0, *) {
      switch family {
      case .accessoryCircular:
        ScanCircularView()
      case .accessoryRectangular:
        ScanRectangularView()
      default:
        ScanSmallView()
      }
    } else {
      ScanSmallView()
    }
  }
}

// MARK: - الويدجت

struct ScanWidget: Widget {
  let kind: String = "ScanWidget"

  private var families: [WidgetFamily] {
    if #available(iOS 16.0, *) {
      return [.systemSmall, .accessoryCircular, .accessoryRectangular]
    }
    return [.systemSmall]
  }

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: ScanProvider()) { entry in
      ScanWidgetEntryView(entry: entry)
    }
    .configurationDisplayName(ScanStrings.galleryName)
    .description(ScanStrings.galleryDescription)
    .supportedFamilies(families)
  }
}

// MARK: - ويدجت "رمزي": رمز بيختاره المستخدم من التطبيق

private enum CodeStrings {
  static var isEnglish: Bool { ScanStrings.isEnglish }
  static var name: String { isEnglish ? "My code" : "رمزي" }
  static var description: String {
    isEnglish
      ? "A code you pick in Ramz: your menu, Wi-Fi or links."
      : "رمز بتختاره من رَمز: المنيو، الواي فاي أو روابطك."
  }
  static var empty: String {
    isEnglish ? "Open Ramz and pick a code" : "افتح رَمز واختار رمز"
  }
}

struct CodeEntry: TimelineEntry {
  let date: Date
  let image: UIImage?
  let title: String
  let id: String
}

/// بيقرأ الرمز من الـ Keychain المشترك (التطبيق بيكتبه بـ RamzSharedKeychain).
private func loadCodeEntry() -> CodeEntry {
  let query: [String: Any] = [
    kSecClass as String: kSecClassGenericPassword,
    kSecAttrService as String: "com.alhasan.ramz.widget",
    kSecAttrAccount as String: "code_widget",
    kSecReturnData as String: true,
    kSecMatchLimit as String: kSecMatchLimitOne,
  ]
  var out: AnyObject?
  guard SecItemCopyMatching(query as CFDictionary, &out) == errSecSuccess,
    let blob = out as? Data,
    let dict = try? PropertyListSerialization.propertyList(from: blob, options: [], format: nil)
      as? [String: Any],
    let png = dict["png"] as? Data,
    let image = UIImage(data: png)
  else {
    return CodeEntry(date: Date(), image: nil, title: "", id: "")
  }
  return CodeEntry(
    date: Date(), image: image,
    title: dict["title"] as? String ?? "",
    id: dict["id"] as? String ?? "")
}

struct CodeProvider: TimelineProvider {
  func placeholder(in context: Context) -> CodeEntry {
    CodeEntry(date: Date(), image: nil, title: "", id: "")
  }

  func getSnapshot(in context: Context, completion: @escaping (CodeEntry) -> Void) {
    completion(loadCodeEntry())
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<CodeEntry>) -> Void) {
    // التطبيق بيطلب تحديث لما المستخدم يغيّر الرمز.
    completion(Timeline(entries: [loadCodeEntry()], policy: .never))
  }
}

struct CodeWidgetView: View {
  var entry: CodeEntry

  private var url: URL {
    var c = URLComponents()
    c.scheme = "ramz"
    c.host = "code"
    c.queryItems = [URLQueryItem(name: "homeWidget", value: nil)]
    if !entry.id.isEmpty { c.queryItems?.append(URLQueryItem(name: "id", value: entry.id)) }
    return c.url ?? scanURL
  }

  var body: some View {
    Group {
      if let image = entry.image {
        VStack(spacing: 4) {
          Image(uiImage: image)
            .resizable()
            .interpolation(.none)
            .scaledToFit()
            .accessibilityHidden(true)
          if !entry.title.isEmpty {
            Text(entry.title)
              .font(.system(size: 13, weight: .bold, design: .rounded))
              .foregroundColor(Color(red: 0.08, green: 0.09, blue: 0.10))
              .lineLimit(1)
              .minimumScaleFactor(0.7)
          }
        }
        .padding(2)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(entry.title.isEmpty ? CodeStrings.name : entry.title)
      } else {
        VStack(spacing: 8) {
          Image(systemName: "qrcode")
            .font(.system(size: 34, weight: .semibold))
            .foregroundColor(ramzBackground)
          Text(CodeStrings.empty)
            .font(.system(size: 13, weight: .semibold, design: .rounded))
            .multilineTextAlignment(.center)
            .foregroundColor(Color(red: 0.36, green: 0.40, blue: 0.44))
        }
        .padding(6)
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .widgetURL(url)
    .scanWidgetBackground(Color.white)
  }
}

struct CodeWidget: Widget {
  let kind: String = "CodeWidget"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: CodeProvider()) { entry in
      CodeWidgetView(entry: entry)
    }
    .configurationDisplayName(CodeStrings.name)
    .description(CodeStrings.description)
    .supportedFamilies([.systemSmall, .systemLarge])
  }
}

// MARK: - الحزمة

@main
struct RamzWidgets: WidgetBundle {
  @WidgetBundleBuilder
  var body: some Widget {
    ScanWidget()
    CodeWidget()
  }
}
