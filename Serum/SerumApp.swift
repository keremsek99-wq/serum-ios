import SwiftUI
import SwiftData
import UniformTypeIdentifiers
import CoreTransferable
import WidgetKit
import UserNotifications

@main
struct SerumApp: App {
    @State private var boot: Boot

    @MainActor
    init() {
        let opened = Store.open()
        _boot = State(initialValue: opened)
        // Anahtar Zinciri ogeleri uygulama silinince kalir. Yeniden kurulumda eski widget
        // goruntusu (ve icindeki bekleyen dozlar) yeni depoya tasinmasin.
        SnapshotStore.clearIfFreshInstall()
        if case .ready(let container) = opened {
            Store.shared = container
            let clear = !UserDefaults.standard.bool(forKey: DataMigration.retatrutideKey)
            DataMigration.repair(container.mainContext, clearRetatrutide: clear)
            if clear { UserDefaults.standard.set(true, forKey: DataMigration.retatrutideKey) }
        }
        UNUserNotificationCenter.current().delegate = NotificationBridge.shared
        Reminders.registerCategories()
    }

    var body: some Scene {
        WindowGroup {
            Group {
                switch boot {
                case .ready(let container):
            RootView()
                .modelContainer(container)
                .environmentObject(PlusEntitlement.shared)
                .dynamicTypeSize(.xSmall ... .accessibility2)
                // Limon cekirdek koyu zeminde okunur; uygulama her zaman koyu gorunumle acilir.
                .preferredColorScheme(.dark)
                case .failed(let message):
                    RecoveryView(message: message) {
                        boot = Store.resetAndOpen()
                    }
                }
            }
        }
    }
}

enum Boot {
    case ready(ModelContainer)
    case failed(String)
}

/// Kurtarma ekranindan depo dosyasinin kendisi paylasilsin, yalnizca adresi degil.
struct StoreFile: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .data) { file in
            SentTransferredFile(file.url)
        }
    }
}

/// Kalici deponun acilmasi, bosaltilmasi ve sifirlanmasi.
@MainActor
enum Store {
    private static var directory: URL { URL.applicationSupportDirectory }
    static var url: URL { directory.appending(path: "Serum.store") }
    static var shared: ModelContainer?

    static func open(allowSimulatedFailure: Bool = true) -> Boot {
        let defaults = UserDefaults.standard
        if allowSimulatedFailure, defaults.bool(forKey: "simulateStoreFailure") {
            return .failed("Test: depo hatası benzetimi.")
        }
        let schema = Schema(versionedSchema: SerumSchemaV5.self)
        do {
            if let seed = defaults.string(forKey: "seedState") {
                // Ekran goruntusu ve test icin: veri bellekte tutulur, kalici depoya dokunulmaz.
                let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
                let container = try ModelContainer(for: schema, migrationPlan: SerumMigrationPlan.self, configurations: config)
                PreviewSeed.apply(seed, to: container.mainContext)
                return .ready(container)
            }
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let config = ModelConfiguration(schema: schema, url: url)
            let container = try ModelContainer(for: schema, migrationPlan: SerumMigrationPlan.self, configurations: config)
            if defaults.bool(forKey: "resetStore") {
                // Test icin: yalnizca "-resetStore YES" argumaniyla calisir.
                try eraseAll(container.mainContext)
            }
            return .ready(container)
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    /// Tum kayitlari siler. Kullanici "Tum veriyi sil" dediginde de kullanilir.
    static func eraseAll(_ context: ModelContext, save: Bool = true) throws {
        // Toplu silme yerine tek tek silinir: acik ekranlarin sorgulari degisikligi boyle gorur.
        for item in try context.fetch(FetchDescriptor<DoseLog>()) { context.delete(item) }
        for item in try context.fetch(FetchDescriptor<DoseSite>()) { context.delete(item) }
        for item in try context.fetch(FetchDescriptor<SymptomNote>()) { context.delete(item) }
        for item in try context.fetch(FetchDescriptor<DailyHabit>()) { context.delete(item) }
        for item in try context.fetch(FetchDescriptor<DailyAnswer>()) { context.delete(item) }
        for item in try context.fetch(FetchDescriptor<SupplyBox>()) { context.delete(item) }
        for item in try context.fetch(FetchDescriptor<WeightEntry>()) { context.delete(item) }
        for item in try context.fetch(FetchDescriptor<Medication>()) { context.delete(item) }
        guard save else { return }
        try context.save()
        // Widget goruntusu Anahtar Zincirinde durur; silinen ilac widget'ta kalmasin.
        SnapshotStore.clear()
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Acilamayan depo dosyalarini kaldirip bos bir depo acar.
    static func resetAndOpen() -> Boot {
        for suffix in ["", "-wal", "-shm"] {
            try? FileManager.default.removeItem(at: URL(fileURLWithPath: url.path + suffix))
        }
        return open(allowSimulatedFailure: false)
    }
}

struct RootView: View {
    @Query private var medications: [Medication]
    @AppStorage(ActiveMedication.stampKey) private var activeStamp: Double = 0
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @EnvironmentObject private var plus: PlusEntitlement

    var body: some View {
        Group {
            if let medication = ActiveMedication.pick(medications, stamp: activeStamp) {
                RootTabs(medication: medication)
            } else {
                OnboardingView()
            }
        }
        // Serum+ hakki her acilista yuklenir; yalnizca paywall acilinca degil.
        .task { await plus.start() }
        // Buyuk surumden sonra Yenilikler, uygun zamanda degerlendirme ekrani (LaunchPromptPolicy).
        .launchPrompts()
        .onChange(of: scenePhase) {
            // Arka planda biten veya iade edilen abonelik one gelince fark edilsin.
            if scenePhase == .active { Task { await plus.refreshEntitlement() } }
        }
        .onChange(of: plus.purchased) {
            // Widget'tan doz kaydi Serum+'a bagli; widget goruntusu yeni hakla yeniden yazilir.
            SnapshotSync.republish(context: context, activeStamp: activeStamp, canLogFromWidget: plus.isPremium)
        }
    }
}

/// Depo acilamadiginda cokmek yerine gosterilen ekran.
struct RecoveryView: View {
    let message: String
    let onReset: () -> Void

    @State private var confirmReset = false

    private var storeExists: Bool {
        FileManager.default.fileExists(atPath: Store.url.path)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("SERUM")
                .font(Theme.display(26))
                .kerning(3)
            Text("Veri deposu açılamadı")
                .font(Theme.display(44))
                .padding(.top, 40)
                .fixedSize(horizontal: false, vertical: true)
            Text("Kayıtların telefonda duruyor olabilir, ama uygulama şu an okuyamıyor. Önce dosyayı dışa aktar, sonra sıfırla.")
                .font(.system(size: 15))
                .foregroundStyle(Theme.ink.opacity(0.85))
                .padding(.top, 12)
            Text(message)
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(Theme.muted)
                .padding(.top, 16)

            Spacer()

            if storeExists {
                ShareLink(item: StoreFile(url: Store.url), preview: SharePreview("Serum depo dosyası")) {
                    Text("Depo dosyasını dışa aktar")
                        .font(.system(size: 16, weight: .semibold))
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
                        .foregroundStyle(Theme.ink)
                }
                .padding(.bottom, 10)
            }
            Button("Depoyu sıfırla") { confirmReset = true }
                .buttonStyle(PrimaryButtonStyle())
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.ground.ignoresSafeArea())
        .foregroundStyle(Theme.ink)
        .confirmationDialog("Tüm kayıtlar silinir ve geri alınamaz.", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Sıfırla ve baştan başla", role: .destructive) { onReset() }
            Button("Vazgeç", role: .cancel) {}
        }
    }
}
