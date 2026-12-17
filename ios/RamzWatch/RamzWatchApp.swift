import SwiftUI
import WatchConnectivity

/// رَمز على Apple Watch: بيعرض الرموز اللي اختارها المستخدم على الآيفون
/// (الأدوات ← رموزك عالساعة). بتوصل بـ applicationContext وبتنحفظ عالساعة،
/// فبتفتح حتى لو الآيفون بعيد.
@main
struct RamzWatchApp: App {
  var body: some Scene {
    WindowGroup {
      ContentView()
    }
  }
}

private let isArabic = (Locale.preferredLanguages.first ?? "").hasPrefix("ar")
private func tr(_ ar: String, _ en: String) -> String { isArabic ? ar : en }

struct WatchCode: Identifiable {
  let id: String
  let title: String
  let linear: Bool
  let image: UIImage
}

final class CodeStore: NSObject, ObservableObject, WCSessionDelegate {
  static let shared = CodeStore()

  @Published var codes: [WatchCode] = []

  private let file: URL = FileManager.default
    .urls(for: .documentDirectory, in: .userDomainMask)[0]
    .appendingPathComponent("codes.plist")

  override init() {
    super.init()
    load()
    if WCSession.isSupported() {
      WCSession.default.delegate = self
      WCSession.default.activate()
    }
  }

  private func load() {
    guard let data = try? Data(contentsOf: file),
      let ctx = try? PropertyListSerialization.propertyList(from: data, format: nil)
        as? [String: Any]
    else { return }
    apply(ctx, save: false)
  }

  private func apply(_ ctx: [String: Any], save: Bool) {
    let raw = ctx["codes"] as? [[String: Any]] ?? []
    let list: [WatchCode] = raw.compactMap { c in
      guard let png = c["png"] as? Data, let img = UIImage(data: png) else { return nil }
      return WatchCode(
        id: c["id"] as? String ?? UUID().uuidString,
        title: c["title"] as? String ?? "",
        linear: c["linear"] as? Bool ?? false,
        image: img)
    }
    DispatchQueue.main.async { self.codes = list }
    if save,
      let data = try? PropertyListSerialization.data(
        fromPropertyList: ctx, format: .binary, options: 0)
    {
      try? data.write(to: file, options: .atomic)
    }
  }

  func session(
    _ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState,
    error: Error?
  ) {
    let ctx = session.receivedApplicationContext
    if !ctx.isEmpty { apply(ctx, save: true) }
  }

  func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any])
  {
    apply(applicationContext, save: true)
  }
}

struct ContentView: View {
  @ObservedObject private var store = CodeStore.shared

  var body: some View {
    if store.codes.isEmpty {
      ScrollView {
        VStack(spacing: 8) {
          Image(systemName: "qrcode")
            .font(.system(size: 34))
            .foregroundColor(.accentColor)
          Text(tr("لسا ما في رموز", "No codes yet"))
            .font(.headline)
          Text(
            tr(
              "على الآيفون: رَمز ← الأدوات ← رموزك عالساعة",
              "On iPhone: Ramz → Tools → Codes on watch")
          )
          .font(.footnote)
          .multilineTextAlignment(.center)
          .foregroundColor(.secondary)
        }
        .padding()
      }
    } else {
      TabView {
        ForEach(store.codes) { code in
          CodePage(code: code)
        }
      }
      .tabViewStyle(.page)
    }
  }
}

struct CodePage: View {
  let code: WatchCode

  var body: some View {
    VStack(spacing: 4) {
      Image(uiImage: code.image)
        .resizable()
        .interpolation(.none)
        .aspectRatio(contentMode: .fit)
        .padding(code.linear ? 4 : 6)
        .background(Color.white)
        .cornerRadius(10)
      if !code.title.isEmpty {
        Text(code.title)
          .font(.footnote)
          .lineLimit(1)
      }
    }
    .padding(.horizontal, 4)
  }
}
