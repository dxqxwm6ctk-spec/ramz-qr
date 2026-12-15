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

@main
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
