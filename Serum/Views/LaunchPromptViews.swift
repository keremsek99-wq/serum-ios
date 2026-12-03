import SwiftUI
import SwiftData
import StoreKit
import UIKit

// MARK: - Kok seviyesinde baglanti

/// Yenilikler ve degerlendirme ekranini uygulamanin kokunden acar; sekme ekranlarina dokunmaz.
///
/// Yalnizca uygulama one gelince, gunde en fazla bir kez ve ekranda baska bir sayfa acik
/// degilken karar verilir. Boylece hicbir akisin ortasinda (paywall, kayit sayfasi) cikmaz.
struct LaunchPromptHost: ViewModifier {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @State private var sheet: PromptSheet?
    @State private var reviewAfterWhatsNew = false
    @State private var evaluatedDay: String?

    enum PromptSheet: Identifiable, Equatable {
        case whatsNew(WhatsNewRelease)
        case review(rated: Bool)

        var id: String {
            switch self {
            case .whatsNew(let release): return "whatsNew-\(release.major)"
            case .review: return "review"
            }
        }
    }

    /// "-promptPreview whatsNew|review|reviewRated": ekran goruntusu ve UI testi icin.
    /// Kalici duruma dokunmaz.
    private var preview: String? { UserDefaults.standard.string(forKey: "promptPreview") }
    private var persists: Bool { preview == nil }

    func body(content: Content) -> some View {
        content
            .task { await evaluate() }
            .onChange(of: scenePhase) {
                if scenePhase == .active { Task { await evaluate() } }
            }
            // Degerlendirme ekrani acilista degil, bir doz kaydedildikten hemen sonra sorulur.
            .onReceive(NotificationCenter.default.publisher(for: .serumDoseLogged)) { _ in
                Task { await evaluate(afterDose: true) }
            }
            .sheet(item: $sheet, onDismiss: afterDismiss) { item in
                switch item {
                case .whatsNew(let release):
                    WhatsNewView(release: release)
                case .review(let rated):
                    ReviewPromptView(initiallyRated: rated, persists: persists)
                }
            }
    }

    @MainActor
    private func evaluate(afterDose: Bool = false) async {
        let defaults = UserDefaults.standard
        // Ekran goruntusu ve testlerde ("-seedState", "-uiTesting") yalnizca acikca istenen onizleme acilir.
        let testMode = defaults.string(forKey: "seedState") != nil || defaults.bool(forKey: "uiTesting")
        if testMode, preview == nil { return }
        let today = LaunchPromptPolicy.dayKey(.now)
        if afterDose {
            guard sheet == nil else { return }
        } else {
            guard evaluatedDay != today, sheet == nil else { return }
            evaluatedDay = today
        }
        if persists, !afterDose {
            LaunchPromptStore.update { LaunchPromptPolicy.recordOpen(&$0, now: .now) }
        }
        // Acilis animasyonu ve baska bir sayfanin acilmasi icin kisa bir bekleme.
        try? await Task.sleep(for: .seconds(1.5))
        for _ in 0..<10 where UIApplication.shared.applicationState != .active {
            try? await Task.sleep(for: .seconds(0.5))
        }
        // Ortam degeri bu kopyada eski kalabilir; uygulamanin guncel durumu UIKit'ten okunur.
        guard UIApplication.shared.applicationState == .active, sheet == nil, !Self.somethingPresented() else {
            // Baska bir sayfa aciksa bu sefer gosterme; bir sonraki one geliste yeniden bakilir.
            if !afterDose { evaluatedDay = nil }
            return
        }
        if let preview {
            showPreview(preview)
            return
        }
        let medications = (try? context.fetchCount(FetchDescriptor<Medication>())) ?? 0
        let doses = (try? context.fetchCount(FetchDescriptor<DoseLog>())) ?? 0
        var first = FetchDescriptor<DoseLog>(sortBy: [SortDescriptor(\.date)])
        first.fetchLimit = 1
        let earliest = (try? context.fetch(first))?.first?.date
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
        var state = LaunchPromptStore.load()
        let decision = LaunchPromptPolicy.decide(
            state: &state, version: version, hasMedication: medications > 0,
            doseCount: doses, earliestActivity: earliest, now: .now
        )
        switch decision {
        case .none:
            break
        case .whatsNew(let release):
            reviewAfterWhatsNew = LaunchPromptPolicy.reviewAllowed(state, earliestActivity: earliest, now: .now)
            sheet = .whatsNew(release)
        case .review:
            // Acilista yalnizca Yenilikler gosterilir; puan istegi doz kaydini bekler.
            guard afterDose else { break }
            LaunchPromptPolicy.markReviewShown(&state, now: .now)
            sheet = .review(rated: false)
        }
        LaunchPromptStore.save(state)
    }

    private func showPreview(_ name: String) {
        switch name {
        case "review":
            sheet = .review(rated: false)
        case "reviewRated":
            sheet = .review(rated: true)
        default:
            let major = LaunchPromptPolicy.major(of: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1")
            guard let release = WhatsNewCatalog.release(forMajor: major) ?? WhatsNewCatalog.releases.last else { return }
            reviewAfterWhatsNew = true
            sheet = .whatsNew(release)
        }
    }

    private func afterDismiss() {
        guard reviewAfterWhatsNew else { return }
        reviewAfterWhatsNew = false
        if persists {
            LaunchPromptStore.update { LaunchPromptPolicy.markReviewShown(&$0, now: .now) }
        }
        // Onceki sayfanin kapanma animasyonu bitsin.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            sheet = .review(rated: false)
        }
    }

    /// Ekranda zaten bir sayfa, uyari veya paylasim penceresi var mi?
    @MainActor
    static func somethingPresented() -> Bool {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .contains { $0.isKeyWindow && $0.rootViewController?.presentedViewController != nil }
    }
}

extension View {
    func launchPrompts() -> some View { modifier(LaunchPromptHost()) }
}

extension Notification.Name {
    /// Ana ekranda bir doz kaydedildiginde yayinlanir.
    static let serumDoseLogged = Notification.Name("serum.doseLogged")
}

// MARK: - Kapat dugmesi

private struct PromptCloseButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Theme.ink)
                .frame(width: 34, height: 34)
                .background(Theme.surface, in: Circle())
                .overlay(Circle().strokeBorder(Theme.line, lineWidth: 1))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Kapat"))
        .accessibilityIdentifier("promptClose")
        .padding(.top, 8)
        .padding(.trailing, 12)
    }
}

// MARK: - Yenilikler

struct WhatsNewView: View {
    let release: WhatsNewRelease
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("YENİLİKLER")
                        .serumLabel(13)
                        .kerning(1.5)
                        .foregroundStyle(Theme.accent)
                    Text(verbatim: "Serum \(release.major).0")
                        .serumDisplay(44)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                }
                .padding(.top, 36)

                VStack(alignment: .leading, spacing: 18) {
                    ForEach(release.items) { item in
                        HStack(alignment: .top, spacing: 14) {
                            Image(systemName: item.symbol)
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(Theme.onAccent)
                                .frame(width: 38, height: 38)
                                .background(Theme.accentFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(item.title)
                                    .serumText(17, weight: .semibold)
                                Text(item.detail)
                                    .serumText(15)
                                    .foregroundStyle(Theme.muted)
                            }
                            .fixedSize(horizontal: false, vertical: true)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                if typeSize.isAccessibilitySize { continueButton }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
        .overlay(alignment: .topTrailing) { PromptCloseButton { dismiss() } }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !typeSize.isAccessibilitySize {
                continueButton
                    .padding(.horizontal, 24)
                    .padding(.top, 12)
                    .padding(.bottom, 8)
                    .background(Theme.ground.ignoresSafeArea())
            }
        }
        .background(Theme.ground.ignoresSafeArea())
        .foregroundStyle(Theme.ink)
    }

    private var continueButton: some View {
        Button("Devam") { dismiss() }
            .buttonStyle(PrimaryButtonStyle())
            .accessibilityIdentifier("whatsNewContinue")
    }
}

// MARK: - Degerlendirme

/// Uygulamanin kendi degerlendirme ekrani. Iki secenek her zaman yan yana durur: puan vermek ve
/// geri bildirim gondermek. "Begendin mi?" suzgeci yok (App Store 5.6.1), odul yok, uydurma yorum yok.
struct ReviewPromptView: View {
    let persists: Bool
    @State private var rated: Bool
    @Environment(\.requestReview) private var requestReview
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    private let quotes = ReviewQuotes.all

    init(initiallyRated: Bool = false, persists: Bool = true) {
        _rated = State(initialValue: initiallyRated)
        self.persists = persists
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                stars
                    .padding(.top, 40)
                VStack(alignment: .leading, spacing: 10) {
                    Text("Serum’u puanlar mısın?")
                        .serumDisplay(40)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    Text("Serum küçük, bağımsız bir uygulama. App Store’daki puanın, aynı yoldan geçen başka insanların onu bulmasına yardım eder.")
                        .serumText(16)
                        .foregroundStyle(Theme.ink.opacity(0.85))
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Bir sorun ya da eksik görürsen geri bildirim de gönderebilirsin.")
                        .serumText(16)
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if ReviewQuotes.visible(quotes) { quoteSection }
                if typeSize.isAccessibilitySize { actions }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
        .overlay(alignment: .topTrailing) { PromptCloseButton { dismiss() } }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !typeSize.isAccessibilitySize {
                actions
                    .padding(.horizontal, 24)
                    .padding(.top, 12)
                    .padding(.bottom, 8)
                    .background(Theme.ground.ignoresSafeArea())
            }
        }
        .background(Theme.ground.ignoresSafeArea())
        .foregroundStyle(Theme.ink)
    }

    /// Bes yildiz ana dugmeyle ayni isi yapar; VoiceOver icin ana dugme yeterli.
    private var stars: some View {
        Button(action: primary) {
            HStack(spacing: 6) {
                ForEach(0..<5, id: \.self) { _ in
                    Image(systemName: "star.fill")
                        .font(.system(size: 30, weight: .semibold))
                        .foregroundStyle(Theme.accentFill)
                }
            }
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHidden(true)
    }

    private var quoteSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("KULLANICILAR NE DİYOR")
                .serumLabel(12)
                .kerning(1.2)
                .foregroundStyle(Theme.accent)
                .accessibilityAddTraits(.isHeader)
            ForEach(quotes) { quote in
                VStack(alignment: .leading, spacing: 6) {
                    Text(verbatim: "“\(quote.text)”")
                        .serumText(15)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(verbatim: quote.author)
                        .serumText(13, weight: .semibold)
                        .foregroundStyle(Theme.muted)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14))
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var actions: some View {
        VStack(spacing: 10) {
            if rated {
                Text("Teşekkürler. İstersen App Store’da birkaç cümle de yazabilirsin.")
                    .serumText(14)
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
            }
            Button(action: primary) {
                rated ? Text("Yorum yaz") : Text("Puan ver")
            }
            .buttonStyle(PrimaryButtonStyle())
            .accessibilityHint(rated ? Text("App Store’da yorum sayfasını açar.") : Text("App Store puanlama penceresini açar."))
            .accessibilityIdentifier("reviewPrimary")

            Button("Geri bildirim gönder") {
                let lang = Locale.current.language.languageCode?.identifier
                let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
                openURL(ReviewLinks.feedback(version: version, languageCode: lang))
            }
            .buttonStyle(SecondaryButtonStyle())
            .accessibilityIdentifier("reviewFeedback")

            Text("Bu ekran en fazla dört ayda bir gelir.")
                .serumText(12)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
        }
    }

    private func primary() {
        if rated {
            openURL(ReviewLinks.writeReview)
            return
        }
        requestReview()
        rated = true
        if persists {
            LaunchPromptStore.update { LaunchPromptPolicy.markRated(&$0) }
        }
        UIAccessibility.post(notification: .announcement, argument: String(localized: "Teşekkürler. İstersen App Store’da birkaç cümle de yazabilirsin."))
    }
}
